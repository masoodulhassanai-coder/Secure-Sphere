import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class CveService {
  final String _baseUrl = 'https://services.nvd.nist.gov/rest/json/cves/2.0';

  // ─────────────────────────────────────────────────────────
  // SEARCH (with severity + date-range filters)
  // ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> searchCves(
      String keyword,
      int startIndex, {
        int resultsPerPage = 4,
        String? severity,
        DateTime? pubStartDate,
        DateTime? pubEndDate,
      }) async {
    try {
      String url = '$_baseUrl?keywordSearch=$keyword'
          '&startIndex=$startIndex'
          '&resultsPerPage=$resultsPerPage';

      // Severity filter
      if (severity != null && severity.isNotEmpty) {
        url += '&cvssV3Severity=${severity.toUpperCase()}';
      }

      // Date-range filter (NVD requires ISO-8601 with timezone)
      if (pubStartDate != null) {
        url += '&pubStartDate=${_nvdDate(pubStartDate)}';
      }
      if (pubEndDate != null) {
        url += '&pubEndDate=${_nvdDate(pubEndDate)}';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () =>
        throw TimeoutException('The NVD server is taking too long.'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final vulnerabilities = data['vulnerabilities'] as List?;
        final totalResults = data['totalResults'] ?? 0;

        List<Map<String, dynamic>> results = [];

        if (vulnerabilities != null) {
          for (var item in vulnerabilities) {
            final cve = item['cve'];
            if (cve == null) continue;

            final id = cve['id'] ?? 'Unknown';
            final descriptions = cve['descriptions'] as List?;
            String description = 'No description available.';
            if (descriptions != null) {
              for (var desc in descriptions) {
                if (desc['lang'] == 'en') {
                  description = desc['value'];
                  break;
                }
              }
            }

            double score = 0.0;
            String apiSeverity = 'UNKNOWN';
            final metrics = cve['metrics'];
            if (metrics != null) {
              if (metrics['cvssMetricV31'] != null &&
                  metrics['cvssMetricV31'].isNotEmpty) {
                score = (metrics['cvssMetricV31'][0]['cvssData']
                ['baseScore'] ??
                    0.0)
                    .toDouble();
                apiSeverity = metrics['cvssMetricV31'][0]['cvssData']
                ['baseSeverity'] ??
                    'UNKNOWN';
              } else if (metrics['cvssMetricV30'] != null &&
                  metrics['cvssMetricV30'].isNotEmpty) {
                score = (metrics['cvssMetricV30'][0]['cvssData']
                ['baseScore'] ??
                    0.0)
                    .toDouble();
                apiSeverity = metrics['cvssMetricV30'][0]['cvssData']
                ['baseSeverity'] ??
                    'UNKNOWN';
              } else if (metrics['cvssMetricV2'] != null &&
                  metrics['cvssMetricV2'].isNotEmpty) {
                score = (metrics['cvssMetricV2'][0]['cvssData']
                ['baseScore'] ??
                    0.0)
                    .toDouble();
                apiSeverity = metrics['cvssMetricV2'][0]['cvssData']
                ['baseSeverity'] ??
                    'UNKNOWN';
              }
            }

            results.add({
              'id': id,
              'description': description,
              'score': score,
              'severity': apiSeverity,
            });
          }
        }

        return {
          'results': results,
          'totalResults': totalResults,
        };
      } else {
        throw Exception('NVD API Error: ${response.statusCode}');
      }
    } on TimeoutException catch (e) {
      throw Exception(e.message);
    } catch (e) {
      throw Exception('Network Error: Could not connect to NVD.');
    }
  }

  // ─────────────────────────────────────────────────────────
  // DIRECT CVE ID LOOKUP
  // ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>?> getCveById(String cveId) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl?cveId=$cveId'),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final vulnerabilities = data['vulnerabilities'] as List?;

        if (vulnerabilities != null && vulnerabilities.isNotEmpty) {
          final cve = vulnerabilities[0]['cve'];

          final descriptions = cve['descriptions'] as List?;
          String description = 'No description available.';
          if (descriptions != null) {
            for (var desc in descriptions) {
              if (desc['lang'] == 'en') {
                description = desc['value'];
                break;
              }
            }
          }

          List<String> references = [];
          final refs = cve['references'] as List?;
          if (refs != null) {
            for (var ref in refs) {
              if (ref['url'] != null) references.add(ref['url']);
            }
          }

          double score = 0.0;
          String apiSeverity = 'UNKNOWN';
          String vectorString = 'N/A';

          final metrics = cve['metrics'];
          if (metrics != null) {
            dynamic cvssData;
            if (metrics['cvssMetricV31'] != null &&
                metrics['cvssMetricV31'].isNotEmpty) {
              cvssData = metrics['cvssMetricV31'][0]['cvssData'];
            } else if (metrics['cvssMetricV30'] != null &&
                metrics['cvssMetricV30'].isNotEmpty) {
              cvssData = metrics['cvssMetricV30'][0]['cvssData'];
            } else if (metrics['cvssMetricV2'] != null &&
                metrics['cvssMetricV2'].isNotEmpty) {
              cvssData = metrics['cvssMetricV2'][0]['cvssData'];
            }

            if (cvssData != null) {
              score = (cvssData['baseScore'] ?? 0.0).toDouble();
              apiSeverity = cvssData['baseSeverity'] ?? 'UNKNOWN';
              vectorString = cvssData['vectorString'] ?? 'N/A';
            }
          }

          return {
            'id': cveId,
            'description': description,
            'score': score,
            'severity': apiSeverity,
            'vector': vectorString,
            'references': references,
            'published': cve['published'] ?? 'Unknown',
          };
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────
  // NVD date format: 2024-01-01T00:00:00.000
  // ─────────────────────────────────────────────────────────
  String _nvdDate(DateTime d) {
    final utc = d.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}T'
        '${utc.hour.toString().padLeft(2, '0')}:'
        '${utc.minute.toString().padLeft(2, '0')}:'
        '${utc.second.toString().padLeft(2, '0')}.000';
  }
}