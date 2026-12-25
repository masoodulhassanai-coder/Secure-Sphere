import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:secure_sphere/config/api.dart';
import 'virustotal_service.dart';

class QrApiService {
  final String _apiKey = ApiKeys.googleSafeBrowsing;
  final String _baseUrl =
      'https://safebrowsing.googleapis.com/v4/threatMatches:find';

  final _vt = VirusTotalService();

  bool _isIpOnlyUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final host = uri.host;

      final ipv4Regex =
      RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$');
      if (ipv4Regex.hasMatch(host)) {
        final parts = host.split('.').map(int.parse).toList();
        return parts.every((p) => p >= 0 && p <= 255);
      }

      if (host.contains(':')) return true;

      return false;
    } catch (_) {
      return false;
    }
  }

  /// Try all combinations of scheme (http/https) and trailing slash
  /// until one returns a threat, or all return safe.
  Future<String> checkUrlSafetyCombined(String url) async {
    debugPrint('=== COMBINED INPUT: $url');

    if (_isIpOnlyUrl(url)) {
      final vt = await _vt.checkUrl(url);
      if (vt['status'] == 'malicious') return 'suspicious_vt';
      return 'ip_safe';
    }

    // Build variants: scheme swap + trailing slash add/remove
    final variants = <String>{url};
    if (url.startsWith('http://')) {
      variants.add(url.replaceFirst('http://', 'https://'));
    } else if (url.startsWith('https://')) {
      variants.add(url.replaceFirst('https://', 'http://'));
    }
    for (final v in List<String>.from(variants)) {
      if (v.endsWith('/')) {
        variants.add(v.substring(0, v.length - 1));
      } else {
        variants.add('$v/');
      }
    }

    debugPrint('=== COMBINED VARIANTS: $variants');

    bool anyError = false;
    for (final v in variants) {
      final r = await checkUrlSafety(v);
      debugPrint('=== GSB "$v" → $r');
      if (r == 'malware' ||
          r == 'phishing' ||
          r == 'unwanted_software' ||
          r == 'malicious') {
        debugPrint('=== COMBINED RESULT: $r');
        return r;
      }
      if (r == 'error') anyError = true;
    }

    // No GSB threat on any variant → check VirusTotal
    final vt = await _vt.checkUrl(url);
    debugPrint('=== VT: ${vt['status']}');
    if (vt['status'] == 'malicious') return 'suspicious_vt';
    if (vt['status'] == 'safe') return 'safe';
    if (anyError) return 'error';

    debugPrint('=== COMBINED RESULT: unknown_domain');
    return 'unknown_domain';
  }

  Future<String> checkUrlSafety(String url) async {
    final trimmed = url.trim();

    final body = jsonEncode({
      "client": {"clientId": "secure_sphere", "clientVersion": "1.0.0"},
      "threatInfo": {
        "threatTypes": [
          "MALWARE",
          "SOCIAL_ENGINEERING",
          "UNWANTED_SOFTWARE",
          "POTENTIALLY_HARMFUL_APPLICATION"
        ],
        "platformTypes": ["ANY_PLATFORM"],
        "threatEntryTypes": ["URL"],
        "threatEntries": [
          {"url": trimmed}
        ]
      }
    });

    debugPrint('>>> GSB URL: "$trimmed" (length=${trimmed.length})');

    http.Response response;
    try {
      response = await http
          .post(
        Uri.parse('$_baseUrl?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      )
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('>>> GSB TRANSPORT ERROR: $e');
      return 'error';
    }

    debugPrint('>>> GSB STATUS: ${response.statusCode}');
    debugPrint('>>> GSB RAW BODY: ${response.body}');

    if (response.statusCode != 200) return 'error';

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (e) {
      debugPrint('>>> GSB JSON ERROR: $e');
      return 'error';
    }

    if (decoded is! Map) return 'error';

    final matches = decoded['matches'];
    if (matches == null) return 'safe';
    if (matches is! List) return 'safe';
    if (matches.isEmpty) return 'safe';

    final first = matches.first;
    if (first is! Map) return 'malware';

    final threatType = first['threatType']?.toString() ?? '';
    debugPrint('>>> GSB THREAT: "$threatType"');

    switch (threatType) {
      case 'MALWARE':
        return 'malware';
      case 'SOCIAL_ENGINEERING':
        return 'phishing';
      case 'UNWANTED_SOFTWARE':
        return 'unwanted_software';
      case 'POTENTIALLY_HARMFUL_APPLICATION':
        return 'malware';
      default:
        return 'malware';
    }
  }

  /// Normalizes any URL-ish string:
  ///   "http:/x"      → "http://x"
  ///   "https:/x"     → "https://x"
  ///   "http://http:/x" → "http://x"
  ///   "//x"          → "http://x"
  ///   "x.com/path"   → "http://x.com/path"
  /// Returns null if not a plausible URL.
  static String? normalizeUrl(String input) {
    var s = input.trim();
    if (s.isEmpty) return null;

    // Collapse repeated scheme prefixes like "http://http:/"
    while (true) {
      final collapsed =
      s.replaceFirst(RegExp(r'^https?:\/+', caseSensitive: false), '');
      if (collapsed == s) break;
      s = collapsed;
    }
    // Strip any leftover leading slashes
    s = s.replaceFirst(RegExp(r'^/+'), '');

    if (!s.contains('.')) return null;

    return 'http://$s';
  }
}