import 'dart:convert';
import 'package:http/http.dart' as http;

class WebSecService {
  final String _baseUrl = 'https://www.websec0.com/api/v1/scan';

  Future<Map<String, dynamic>?> scanWebsite(String host) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'host': host}),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final raw = jsonDecode(response.body);

        // 👇 Debug: uncomment to inspect raw response
        // print('WEBSEC RAW: ${jsonEncode(raw)}');

        return _normalizeResponse(raw);
      } else {
        throw Exception('Scan failed. Status: ${response.statusCode}');
      }
    } catch (e) {
      print("WebSec Error: $e");
      throw Exception('Could not scan website. Check the domain name.');
    }
  }

  // ============================================================
  // 👇 NORMALIZER: Guarantees a consistent shape no matter what
  // the API actually returns (nulls, missing fields, wrong types)
  // ============================================================
  Map<String, dynamic> _normalizeResponse(dynamic raw) {
    if (raw is! Map) {
      return {
        'tlsGrade': 'N/A',
        'headersGrade': 'N/A',
        'findings': <Map<String, dynamic>>[],
      };
    }

    // -------- TLS --------
    String tlsGrade = 'N/A';
    final tls = raw['tls'];
    if (tls is Map) {
      final g = tls['grade'];
      if (g != null && g.toString().trim().isNotEmpty) {
        tlsGrade = g.toString().trim();
      }
    }

    // -------- HEADERS --------
    String headersGrade = 'N/A';
    final headers = raw['headers'];
    if (headers is Map) {
      final g = headers['grade'];
      if (g != null && g.toString().trim().isNotEmpty) {
        headersGrade = g.toString().trim();
      }
      // Some APIs return 'score' instead of 'grade'
      if (headersGrade == 'N/A' && headers['score'] != null) {
        headersGrade = headers['score'].toString();
      }
    }

    // -------- FINDINGS --------
    final List<Map<String, dynamic>> findings = [];
    final rawFindings = raw['findings'];

    if (rawFindings is List) {
      for (var f in rawFindings) {
        if (f is! Map) continue;

        // Skip 'pass' findings (only show real issues)
        final status = (f['status'] ?? '').toString().toLowerCase();
        if (status == 'pass' || status == 'passed' || status == 'ok') {
          continue;
        }

        final title = _safeString(f['title'] ?? f['name'] ?? f['check']);
        final description =
        _safeString(f['description'] ?? f['detail'] ?? f['message']);
        final remediation =
        _safeString(f['remediation'] ?? f['fix'] ?? f['recommendation']);
        final severity =
        _normalizeSeverity(f['severity'] ?? f['level'] ?? status);

        // Only include if there's at least a title
        if (title.isEmpty) continue;

        findings.add({
          'title': title,
          'description': description,
          'remediation': remediation,
          'severity': severity,
        });
      }
    }

    // -------- Fallback: if API returned no findings but grades are bad --------
    if (findings.isEmpty) {
      if (tlsGrade != 'N/A' &&
          tlsGrade.isNotEmpty &&
          !tlsGrade.startsWith('A') &&
          !tlsGrade.startsWith('B')) {
        findings.add({
          'title': 'TLS Configuration Issues',
          'description':
          'The server TLS configuration received a grade of "$tlsGrade". '
              'This usually means outdated protocols (TLS 1.0/1.1), weak cipher suites, '
              'or certificate problems.',
          'remediation':
          'Disable TLS 1.0 and TLS 1.1. Use only TLS 1.2+ with strong cipher suites '
              '(ECDHE + AES-GCM). Ensure the certificate is valid and from a trusted CA.',
          'severity': tlsGrade.startsWith('T') ? 'high' : 'medium',
        });
      }

      if (headersGrade != 'N/A' &&
          headersGrade.isNotEmpty &&
          !headersGrade.startsWith('A') &&
          !headersGrade.startsWith('B')) {
        findings.add({
          'title': 'Missing Security Headers',
          'description':
          'The site scored "$headersGrade" on HTTP security headers. '
              'Critical headers like Content-Security-Policy, Strict-Transport-Security, '
              'X-Frame-Options, or X-Content-Type-Options are missing or misconfigured.',
          'remediation':
          'Add these headers at the web server or CDN level:\n'
              '• Strict-Transport-Security: max-age=31536000; includeSubDomains\n'
              '• Content-Security-Policy: default-src \'self\'\n'
              '• X-Content-Type-Options: nosniff\n'
              '• X-Frame-Options: DENY\n'
              '• Referrer-Policy: strict-origin-when-cross-origin',
          'severity':
          headersGrade.startsWith('F') ? 'high' : 'medium',
        });
      }
    }

    return {
      'tlsGrade': tlsGrade,
      'headersGrade': headersGrade,
      'findings': findings,
    };
  }

  // Helper: safely convert any value to string
  String _safeString(dynamic v) {
    if (v == null) return '';
    return v.toString().trim();
  }

  // Helper: normalize severity to critical/high/medium/low/info
  String _normalizeSeverity(dynamic sev) {
    final s = _safeString(sev).toLowerCase();
    if (s.contains('crit')) return 'critical';
    if (s.contains('high') || s.contains('fail')) return 'high';
    if (s.contains('med') || s.contains('warn')) return 'medium';
    if (s.contains('low')) return 'low';
    return 'medium';
  }
}