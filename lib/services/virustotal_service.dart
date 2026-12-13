import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:secure_sphere/config/api.dart';

class VirusTotalService {
  final String _apiKey = ApiKeys.virusTotal;
  final String _filesUrl = 'https://www.virustotal.com/api/v3/files';
  final String _urlsUrl = 'https://www.virustotal.com/api/v3/urls';

  Future<Map<String, dynamic>> checkHash(String fileHash) async {
    try {
      // 👈 FIX: Added timeout to prevent app hang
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

        int malicious = (stats['malicious'] ?? 0).toInt();
        int suspicious = (stats['suspicious'] ?? 0).toInt();
        int undetected = (stats['undetected'] ?? 0).toInt();
        int harmless = (stats['harmless'] ?? 0).toInt();
        int typeUnsupported = (stats['type-unsupported'] ?? 0).toInt();

        int totalEngines = malicious +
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
        } else {
          return {
            'status': 'safe',
            'title': 'FILE IS SECURE',
            'message': 'No security engines flagged this file.',
            'details': 'Scanned by $totalEngines engines with 0 detections.',
          };
        }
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
          final malicious = (stats['malicious'] ?? 0).toInt();
          final suspicious = (stats['suspicious'] ?? 0).toInt();
          final harmless = (stats['harmless'] ?? 0).toInt();
          final undetected = (stats['undetected'] ?? 0).toInt();
          final total = malicious + suspicious + harmless + undetected;

          if (malicious > 0 || suspicious > 0) {
            return {
              'status': 'malicious',
              'title': 'THREAT DETECTED',
              'message':
              '$malicious engine(s) flagged this URL as malicious.',
              'details': 'Out of $total engines. DO NOT open this link.',
            };
          }
          return {
            'status': 'safe',
            'title': 'URL APPEARS SAFE',
            'message': 'No engines flagged this URL.',
            'details':
            'Scanned by $total engines. Brand-new phishing pages may not be detected.',
          };
        }
      }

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