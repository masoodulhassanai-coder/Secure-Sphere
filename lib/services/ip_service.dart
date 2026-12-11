import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:secure_sphere/config/api.dart';

class IpReputationService {
  final String _apiKey = ApiKeys.abuseIpDb;
  final String _baseUrl = 'https://api.abuseipdb.com/api/v2/check';

  Future<Map<String, dynamic>> checkReputation(String ipAddress) async {
    try {
      // 👈 FIX: Added timeout
      final response = await http.get(
        Uri.parse('$_baseUrl?ipAddress=$ipAddress&maxAgeInDays=90'),
        headers: {
          'Key': _apiKey,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['data'];
      } else {
        throw Exception('Failed to check IP reputation. Check your API key.');
      }
    } catch (e) {
      throw Exception('Reputation Error: $e');
    }
  }
}

class IpLocationService {
  final String _baseUrl = 'http://ip-api.com/json';

  Future<Map<String, dynamic>?> getLocation(String ipAddress) async {
    try {
      // 👈 FIX: Added timeout
      final response = await http.get(
        Uri.parse('$_baseUrl/$ipAddress'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return data;
        }
      }
      return null;
    } catch (e) {
      print("Location Service Error: $e");
      return null;
    }
  }
}

class PortScannerService {
  static const Map<int, String> commonPorts = {
    21: 'FTP',
    22: 'SSH',
    23: 'Telnet',
    25: 'SMTP',
    53: 'DNS',
    80: 'HTTP',
    110: 'POP3',
    143: 'IMAP',
    443: 'HTTPS',
    445: 'SMB',
    3306: 'MySQL',
    3389: 'RDP',
    5432: 'PostgreSQL',
    8080: 'HTTP-Alt',
    8443: 'HTTPS-Alt',
  };

  Future<bool> checkPort(
      String host,
      int port, {
        Duration timeout = const Duration(seconds: 2),
      }) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: timeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      // 👈 FIX: Guaranteed socket cleanup to prevent memory leak
      socket?.destroy();
    }
  }

  Future<String?> resolveHost(String host) async {
    try {
      final lookup = await InternetAddress.lookup(host);
      if (lookup.isEmpty) return null;
      return lookup.first.address;
    } catch (_) {
      return null;
    }
  }

  List<int> parsePorts(String raw) {
    return raw
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .where((p) => p > 0 && p <= 65535)
        .toList();
  }
}