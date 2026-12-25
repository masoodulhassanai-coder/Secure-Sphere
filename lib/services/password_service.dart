import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class PasswordService {
  final String _baseUrl = 'https://api.pwnedpasswords.com/range';

  Future<int> checkPasswordLeaks(String password) async {
    try {
      final bytes = utf8.encode(password);
      final digest = sha1.convert(bytes);
      final hashString = digest.toString().toUpperCase();

      final prefix = hashString.substring(0, 5);
      final suffix = hashString.substring(5);

      // 👈 FIX: Added timeout to prevent app hang
      final response = await http.get(
        Uri.parse('$_baseUrl/$prefix'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final lines = response.body.split('\n');

        for (var line in lines) {
          final parts = line.split(':');
          if (parts.length == 2 && parts[0] == suffix) {
            return int.tryParse(parts[1].trim()) ?? 0;
          }
        }
        return 0;
      }
      return 0;
    } catch (e) {
      print("Password API Error: $e");
      throw Exception('Could not check password. Check internet.');
    }
  }
}