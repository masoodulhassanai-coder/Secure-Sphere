import 'dart:convert';
import 'package:http/http.dart' as http;

class OtpService {
  static final OtpService _instance = OtpService._internal();
  factory OtpService() => _instance;
  OtpService._internal();

  final String baseUrl = 'https://Masood537.pythonanywhere.com';

  Future<bool> generateOtp(String email, {String purpose = 'verify_email'}) async {
    try {
      // 👈 FIX: Added timeout
      final response = await http.post(
        Uri.parse('$baseUrl/generate-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'purpose': purpose,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      print("Error generating OTP: $e");
      return false;
    }
  }

  Future<bool> verifyOtp(String email, String enteredOtp, {String purpose = 'verify_email'}) async {
    try {
      // 👈 FIX: Added timeout
      final response = await http.post(
        Uri.parse('$baseUrl/verify-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'otp': enteredOtp,
          'purpose': purpose,
        }),
      ).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (e) {
      print("Error verifying OTP: $e");
      return false;
    }
  }
}