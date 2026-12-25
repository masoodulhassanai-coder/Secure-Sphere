import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

// ==========================================
// URL EXPANDER SERVICE
// ==========================================
class UrlExpanderService {
  Future<Map<String, dynamic>> expandUrl(String url) async {
    try {
      String targetUrl = url.trim();
      if (targetUrl.isEmpty) {
        return {'success': false, 'error': 'Empty URL'};
      }
      if (!targetUrl.startsWith('http://') &&
          !targetUrl.startsWith('https://')) {
        targetUrl = 'https://$targetUrl';
      }

      Uri currentUri;
      try {
        currentUri = Uri.parse(targetUrl);
      } catch (_) {
        return {'success': false, 'error': 'Invalid URL'};
      }

      final List<Map<String, String>> redirectChain = [];
      const int maxHops = 10;
      int hops = 0;

      // Follow redirects manually
      while (hops++ < maxHops) {
        Map<String, String> hop;
        String? location;

        try {
          final request = http.Request('GET', currentUri);
          request.followRedirects = false;
          request.headers['User-Agent'] = 'Mozilla/5.0';

          final streamed = await request
              .send()
              .timeout(const Duration(seconds: 10));

          // Drain the body with its own timeout so a slow stream can't hang us
          try {
            await streamed.stream
                .drain<void>()
                .timeout(const Duration(seconds: 5));
          } catch (_) {
            // ignore drain failures — we already have the status/headers
          }

          hop = {
            'url': currentUri.toString(),
            'status': streamed.statusCode.toString(),
          };
          location = streamed.headers['location'];
        } catch (e) {
          // A single hop failed — record it and stop
          redirectChain.add({
            'url': currentUri.toString(),
            'status': 'ERR',
          });
          break;
        }

        redirectChain.add(hop);

        final status = int.tryParse(hop['status']!) ?? 0;
        if (status >= 300 && status < 400 && location != null) {
          Uri? next;
          try {
            next = currentUri.resolve(location);
          } catch (_) {
            next = null;
          }
          if (next == null ||
              (next.scheme != 'http' && next.scheme != 'https')) {
            // Bad/unsupported redirect — stop cleanly
            break;
          }
          currentUri = next;
        } else {
          break;
        }
      }

      // Fetch the page title (best-effort, timeout, safe)
      String? title;
      try {
        final finalResponse = await http
            .get(
          currentUri,
          headers: {'User-Agent': 'Mozilla/5.0'},
        )
            .timeout(const Duration(seconds: 8));
        if (finalResponse.statusCode == 200) {
          final body = finalResponse.body;
          final match =
          RegExp(r'<title[^>]*>([^<]*)</title>', caseSensitive: false)
              .firstMatch(body);
          title = match?.group(1)?.trim();
          if (title != null && title!.isEmpty) title = null;
        }
      } catch (_) {
        // Title is optional
      }

      return {
        'original': targetUrl,
        'expanded': currentUri.toString(),
        'chain': redirectChain,
        'title': title,
        'success': true,
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }
}

// ==========================================
// JWT DECODER SERVICE
// ==========================================
class JwtDecoderService {
  Map<String, dynamic> decodeJwt(String token) {
    try {
      final parts = token.trim().split('.');
      if (parts.length != 3) {
        return {
          'success': false,
          'error':
          'Invalid JWT format. Must have 3 parts (header.payload.signature)',
        };
      }

      Map<String, dynamic> header;
      Map<String, dynamic> payload;
      try {
        header = _decodeBase64Url(parts[0]);
      } catch (_) {
        return {'success': false, 'error': 'Could not decode JWT header'};
      }
      try {
        payload = _decodeBase64Url(parts[1]);
      } catch (_) {
        return {'success': false, 'error': 'Could not decode JWT payload'};
      }

      final signatureLength = parts[2].length;

      return {
        'success': true,
        'header': header,
        'payload': payload,
        'signatureLength': signatureLength,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Map<String, dynamic> _decodeBase64Url(String input) {
    String padded = input;
    while (padded.length % 4 != 0) {
      padded += '=';
    }
    padded = padded.replaceAll('-', '+').replaceAll('_', '/');
    final decoded = utf8.decode(base64.decode(padded));
    final parsed = jsonDecode(decoded);
    if (parsed is! Map) {
      throw const FormatException('JWT part is not a JSON object');
    }
    return Map<String, dynamic>.from(parsed);
  }

  Map<String, String> extractClaims(Map<String, dynamic> payload) {
    final claims = <String, String>{};
    final claimMap = {
      'iss': 'Issuer',
      'sub': 'Subject',
      'aud': 'Audience',
      'exp': 'Expires At',
      'nbf': 'Not Before',
      'iat': 'Issued At',
      'jti': 'JWT ID',
    };

    for (final entry in claimMap.entries) {
      if (!payload.containsKey(entry.key)) continue;
      final value = payload[entry.key];
      if ((entry.key == 'exp' || entry.key == 'nbf' || entry.key == 'iat') &&
          value is int) {
        try {
          final dt = DateTime.fromMillisecondsSinceEpoch(value * 1000);
          claims[entry.value] = '${dt.toLocal()} (${_timeAgo(dt)})';
        } catch (_) {
          claims[entry.value] = value.toString();
        }
      } else {
        claims[entry.value] = value.toString();
      }
    }
    return claims;
  }

  String _timeAgo(DateTime dt) {
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative) {
      return 'expired ${_formatDuration(-diff)} ago';
    }
    return 'expires in ${_formatDuration(diff)}';
  }

  String _formatDuration(Duration d) {
    if (d.inDays > 0) return '${d.inDays}d';
    if (d.inHours > 0) return '${d.inHours}h';
    if (d.inMinutes > 0) return '${d.inMinutes}m';
    return '${d.inSeconds}s';
  }
}