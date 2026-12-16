import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class BreachCheckService {
  // Returns true if the password is found in a breach, false otherwise.
  Future<bool> isPasswordBreached(String password) async {
    try {
      // 1. Compute SHA-1 hash locally
      final bytes = utf8.encode(password);
      final digest = sha1.convert(bytes);
      final fullHash = digest.toString().toUpperCase();

      // 2. Split hash into prefix (5 chars) and suffix
      final prefix = fullHash.substring(0, 5);
      final suffix = fullHash.substring(5);

      // 3. Query HIBP Pwned Passwords API (k-Anonymity)
      final response = await http.get(
        Uri.parse('https://api.pwnedpasswords.com/range/$prefix'),
        headers: {'User-Agent': 'SecureSphere-App'},
      ).timeout(const Duration(seconds: 10)); // 👈 FIX: Added timeout

      if (response.statusCode != 200) {
        // If API fails, don't block the user (fail open for UX)
        return false;
      }

      // 4. Search for the suffix in the response body
      final lines = response.body.split('\n');
      for (final line in lines) {
        final parts = line.split(':');
        if (parts.length == 2 && parts[0] == suffix) {
          return true; // 🔥 Breached!
        }
      }

      return false; // Not found in breach list
    } catch (e) {
      // On network error or timeout, don't block the user
      return false;
    }
  }
}