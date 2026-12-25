import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:secure_sphere/config/api.dart';

enum BreachResultType { clean, breached, error }

class BreachResult {
  final BreachResultType type;
  final int breachCount;
  final String? errorMessage;

  BreachResult._(this.type, {this.breachCount = 0, this.errorMessage});

  factory BreachResult.clean() => BreachResult._(BreachResultType.clean);

  factory BreachResult.breached(int count) =>
      BreachResult._(BreachResultType.breached, breachCount: count);

  factory BreachResult.error(String message) =>
      BreachResult._(BreachResultType.error, errorMessage: message);
}

class BreachService {
  Future<BreachResult> checkEmailBreaches(String email) async {
    if (ApiKeys.leakCheck.isEmpty || ApiKeys.leakCheck == 'YOUR_LEAKCHECK_API_KEY_HERE') {
      return BreachResult.error('LeakCheck API key is not configured.');
    }

    final encodedEmail = Uri.encodeComponent(email.trim());
    final uri = Uri.parse('https://leakcheck.io/api/public?check=$encodedEmail&type=sources');

    http.Response response;
    try {
      response = await http.get(
        uri,
        headers: {
          'X-API-Key': ApiKeys.leakCheck,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      return BreachResult.error('Request timed out.');
    } catch (e) {
      return BreachResult.error('Could not reach LeakCheck.');
    }

    if (response.statusCode == 429) {
      return BreachResult.error('Daily free quota reached.');
    }
    if (response.statusCode != 200) {
      return BreachResult.error('LeakCheck error (HTTP ${response.statusCode}).');
    }

    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (e) {
      return BreachResult.error('Invalid JSON from LeakCheck.');
    }

    if (data is! Map) {
      return BreachResult.error('Unexpected response format.');
    }

    // 👇 THE FIX: Handle LeakCheck's "Not found" response as SAFE
    final error = data['error'];

    if (error != null) {
      final errorStr = error.toString().toLowerCase();

      // If LeakCheck says "Not found", it means the email is SAFE (Green screen)!
      if (errorStr.contains('not found')) {
        return BreachResult.clean();
      }

      // If it's any other error (like "Invalid API key"), show the error
      return BreachResult.error(error.toString());
    }

    // If there's no error, check the found count
    final found = data['found'];
    final sources = data['sources'];

    if (found == 0 || sources == null || (sources is List && sources.isEmpty)) {
      return BreachResult.clean();
    }

    if (found is int && found > 0) {
      return BreachResult.breached(found);
    }

    if (sources is List && sources.isNotEmpty) {
      return BreachResult.breached(sources.length);
    }

    return BreachResult.error('Could not determine breach count.');
  }
}