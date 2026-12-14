import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:secure_sphere/config/api.dart';
import 'virustotal_service.dart';

class QrApiService {
  final String _apiKey = ApiKeys.googleSafeBrowsing;
  final String _baseUrl =
      'https://safebrowsing.googleapis.com/v4/threatMatches:find';

  final _vt = VirusTotalService();

  /// Detect if the URL's host is a raw IP address (v4 or v6)
  bool _isIpOnlyUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final host = uri.host;

      // IPv4: four dot-separated numbers
      final ipv4Regex =
      RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');
      if (ipv4Regex.hasMatch(host)) {
        final parts = host.split('.').map(int.parse).toList();
        return parts.every((p) => p >= 0 && p <= 255);
      }

      // IPv6: contains colons
      if (host.contains(':')) return true;

      return false;
    } catch (_) {
      return false;
    }
  }

  /// Smart URL safety check — no double scanning.
  Future<String> checkUrlSafetyCombined(String url) async {
    final isIp = _isIpOnlyUrl(url);

    if (isIp) {
      // RAW IP → VirusTotal only
      final vt = await _vt.checkUrl(url);

      if (vt['status'] == 'malicious') return 'suspicious_vt';
      if (vt['status'] == 'safe' || vt['status'] == 'unknown') {
        return 'ip_safe';
      }
      return 'error';
    }

    // DOMAIN → Google Safe Browsing only
    final gsb = await checkUrlSafety(url);
    if (gsb != 'safe') return gsb;

    return 'safe';
  }

  Future<String> checkUrlSafety(String url) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "client": {"clientId": "secure_sphere", "clientVersion": "1.0.0"},
          "threatInfo": {
            "threatTypes": [
              "MALWARE",
              "SOCIAL_ENGINEERING",
              "UNWANTED_SOFTWARE"
            ],
            "platformTypes": ["ANY_PLATFORM"],
            "threatEntryTypes": ["URL"],
            "threatEntries": [
              {"url": url}
            ]
          }
        }),
      ).timeout(const Duration(seconds: 15)); // 👈 FIX: Added timeout

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['matches'] == null || (data['matches'] as List).isEmpty) {
          return "safe";
        } else {
          final matches = data['matches'] as List;
          if (matches.isNotEmpty) {
            String threatType = matches.first['threatType'] ?? "UNKNOWN";
            if (threatType == "MALWARE") return "malware";
            if (threatType == "SOCIAL_ENGINEERING") return "phishing";
            if (threatType == "UNWANTED_SOFTWARE") {
              return "unwanted_software";
            }
          }
          return "malicious";
        }
      }
      return "error";
    } catch (e) {
      return "error";
    }
  }
}