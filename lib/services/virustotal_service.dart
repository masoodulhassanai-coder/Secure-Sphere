import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:secure_sphere/config/api.dart';

class VirusTotalService {
  final String _apiKey = ApiKeys.virusTotal;
  final String _filesUrl = 'https://www.virustotal.com/api/v3/files';
  final String _urlsUrl = 'https://www.virustotal.com/api/v3/urls';

  Future<Map<String, dynamic>> checkHash(String fileHash) async {
    try {
      final response = await http.get(
        Uri.parse('$_filesUrl/$fileHash'),
        headers: {
          'x-apikey': _apiKey,
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final stats = data['data']['attributes']['last_analysis_stats'];

        final int malicious = (stats['malicious'] ?? 0).toInt();
        final int suspicious = (stats['suspicious'] ?? 0).toInt();
        final int undetected = (stats['undetected'] ?? 0).toInt();
        final int harmless = (stats['harmless'] ?? 0).toInt();
        final int typeUnsupported =
        (stats['type-unsupported'] ?? 0).toInt();

        final int totalEngines = malicious +
            suspicious +
            undetected +
            harmless +
            typeUnsupported;

        if (malicious > 0 || suspicious > 0) {
          return {
            'status': 'malicious',
            'title': 'THREAT DETECTED',
            'message':
            '$malicious security engines flagged this file as malicious.',
            'details': 'Out of $totalEngines engines. DO NOT open this file.',
          };
        }

        return {
          'status': 'safe',
          'title': 'FILE IS SECURE',
          'message': 'No security engines flagged this file.',
          'details': 'Scanned by $totalEngines engines with 0 detections.',
        };
      } else if (response.statusCode == 404) {
        return {
          'status': 'unknown',
          'title': 'UNKNOWN FILE',
          'message': 'This file is not in the VirusTotal database.',
          'details':
          'It has never been scanned before. Proceed with caution.',
        };
      } else if (response.statusCode == 429) {
        return {
          'status': 'error',
          'title': 'RATE LIMIT REACHED',
          'message': 'Too many requests.',
          'details': 'Please wait 1 minute before scanning again.',
        };
      }

      return {
        'status': 'error',
        'title': 'SCAN FAILED',
        'message': 'Could not connect to VirusTotal.',
        'details': 'Check your internet or API key.',
      };
    } catch (e) {
      return {
        'status': 'error',
        'title': 'NETWORK ERROR',
        'message': 'Failed to reach VirusTotal.',
        'details': 'Check your internet connection.',
      };
    }
  }

  Future<Map<String, dynamic>> checkUrl(String url) async {
    try {
      final submit = await http.post(
        Uri.parse(_urlsUrl),
        headers: {
          'x-apikey': _apiKey,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: 'url=${Uri.encodeComponent(url)}',
      ).timeout(const Duration(seconds: 10));

      if (submit.statusCode == 429) {
        return {
          'status': 'error',
          'title': 'RATE LIMIT',
          'message': 'VirusTotal rate limit reached.',
          'details': 'Free tier: 4 req/min. Wait a minute and retry.',
        };
      }
      if (submit.statusCode != 200) {
        return {
          'status': 'error',
          'title': 'SCAN FAILED',
          'message': 'Could not submit URL to VirusTotal.',
          'details': 'HTTP ${submit.statusCode}',
        };
      }

      final analysisId = jsonDecode(submit.body)['data']['id'];
      if (analysisId == null) {
        return {
          'status': 'error',
          'title': 'SCAN FAILED',
          'message': 'No analysis ID returned.',
          'details': 'Try again.',
        };
      }

      for (int i = 0; i < 5; i++) {
        await Future.delayed(const Duration(seconds: 4));

        final res = await http.get(
          Uri.parse(
              'https://www.virustotal.com/api/v3/analyses/$analysisId'),
          headers: {'x-apikey': _apiKey},
        ).timeout(const Duration(seconds: 10));

        if (res.statusCode != 200) continue;

        final data = jsonDecode(res.body);
        final status = data['data']['attributes']['status'];

        if (status == 'completed') {
          final stats = data['data']['attributes']['stats'];
          final int malicious = (stats['malicious'] ?? 0).toInt();
          final int suspicious = (stats['suspicious'] ?? 0).toInt();
          final int harmless = (stats['harmless'] ?? 0).toInt();
          final int undetected = (stats['undetected'] ?? 0).toInt();
          final int total = malicious + suspicious + harmless + undetected;

          if (malicious > 0 || suspicious > 0) {
            return {
              'status': 'malicious',
              'title': 'THREAT DETECTED',
              'message':
              '$malicious engine(s) flagged this URL as malicious.',
              'details': 'Out of $total engines. DO NOT open this link.',
            };
          }

          // FIX: 0 detections on a freshly submitted URL is NOT proof of safety.
          // If no engine has marked it harmless either, treat as unknown.
          if (harmless == 0 && undetected == total) {
            return {
              'status': 'unknown',
              'title': 'UNVERIFIED URL',
              'message':
              'No engine flagged this URL, but it has no established history.',
              'details':
              'Brand-new sites are often clean only because no one has '
                  'scanned them yet. Treat with caution.',
            };
          }

          return {
            'status': 'safe',
            'title': 'URL APPEARS SAFE',
            'message': 'No engines flagged this URL.',
            'details':
            'Scanned by $total engines. Brand-new phishing pages may not be '
                'detected.',
          };
        }
      }

      // FIX: analysis never completed → unknown, not safe, not error
      return {
        'status': 'unknown',
        'title': 'ANALYSIS INCOMPLETE',
        'message': 'VirusTotal did not finish in time.',
        'details': 'Try again in a minute.',
      };
    } catch (e) {
      return {
        'status': 'error',
        'title': 'NETWORK ERROR',
        'message': 'Could not reach VirusTotal.',
        'details': 'Check your internet connection.',
      };
    }
  }
}