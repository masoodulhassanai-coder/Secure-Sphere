import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class OtpService {
  static final OtpService _instance = OtpService._internal();
  factory OtpService() => _instance;
  OtpService._internal();

  // 👈 FIX: lowercase, no trailing slash
  final String baseUrl = 'https://masood537.pythonanywhere.com';

  Future<bool> generateOtp(String email, {String purpose = 'verify_email'}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/generate-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'purpose': purpose}),
      ).timeout(const Duration(seconds: 15));

      // 👈 FIX: log status + body so failures are visible
      print("GENERATE OTP -> ${response.statusCode} | ${response.body}");

      // 👈 FIX: accept 200/201/202 instead of only 200
      return response.statusCode >= 200 && response.statusCode < 300;
    } on TimeoutException {
      print("GENERATE OTP -> timeout after 15s");
      return false;
    } catch (e) {
      print("GENERATE OTP -> network error: $e");
      return false;
    }
  }

  Future<bool> verifyOtp(String email, String enteredOtp, {String purpose = 'verify_email'}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/verify-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'otp': enteredOtp,
          'purpose': purpose,
        }),
      ).timeout(const Duration(seconds: 15));

      print("VERIFY OTP -> ${response.statusCode} | ${response.body}");

      return response.statusCode >= 200 && response.statusCode < 300;
    } on TimeoutException {
      print("VERIFY OTP -> timeout after 15s");
      return false;
    } catch (e) {
      print("VERIFY OTP -> network error: $e");
      return false;
    }
  }
}