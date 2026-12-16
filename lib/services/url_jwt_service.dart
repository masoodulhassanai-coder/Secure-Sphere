import 'dart:convert';
import 'package:http/http.dart' as http;

// ==========================================
// URL EXPANDER SERVICE
// ==========================================
class UrlExpanderService {
  Future<Map<String, dynamic>> expandUrl(String url) async {
    try {
      String targetUrl = url.trim();
      if (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://')) {
        targetUrl = 'https://$targetUrl';
      }

      final uri = Uri.parse(targetUrl);
      final List<Map<String, String>> redirectChain = [];

      var currentUri = uri;
      int maxHops = 10;

      while (maxHops-- > 0) {
        final request = http.Request('GET', currentUri);
        request.followRedirects = false;

        final streamed = await request.send().timeout(const Duration(seconds: 10));
        final status = streamed.statusCode;
        final location = streamed.headers['location'];

        await streamed.stream.drain();

        redirectChain.add({
          'url': currentUri.toString(),
          'status': status.toString(),
        });

        if (status >= 300 && status < 400 && location != null) {
          currentUri = currentUri.resolve(location);
        } else {
          break;
        }
      }

      String? title;
      try {
        final finalResponse = await http
            .get(currentUri, headers: {'User-Agent': 'Mozilla/5.0'})
            .timeout(const Duration(seconds: 8)); // Fixed timeout

        final match = RegExp(r'<title[^>]*>([^<]*)</title>', caseSensitive: false)
            .firstMatch(finalResponse.body);
        if (match != null) title = match.group(1)?.trim();
      } catch (_) {}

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
        throw Exception('Invalid JWT format. Must have 3 parts (header.payload.signature)');
      }

      final header = _decodeBase64Url(parts[0]);
      final payload = _decodeBase64Url(parts[1]);
      final signatureLength = parts[2].length;

      return {
        'success': true,
        'header': header,
        'payload': payload,
        'signatureLength': signatureLength,
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  Map<String, dynamic> _decodeBase64Url(String input) {
    String padded = input;
    while (padded.length % 4 != 0) {
      padded += '=';
    }
    padded = padded.replaceAll('-', '+').replaceAll('_', '/');
    final decoded = utf8.decode(base64.decode(padded));
    return Map<String, dynamic>.from(jsonDecode(decoded));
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
      if (payload.containsKey(entry.key)) {
        final value = payload[entry.key];
        if ((entry.key == 'exp' || entry.key == 'nbf' || entry.key == 'iat') &&
            value is int) {
          final dt = DateTime.fromMillisecondsSinceEpoch(value * 1000);
          claims[entry.value] = '${dt.toLocal()} (${_timeAgo(dt)})';
        } else {
          claims[entry.value] = value.toString();
        }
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