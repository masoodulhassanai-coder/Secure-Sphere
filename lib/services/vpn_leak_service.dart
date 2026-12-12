import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class VpnLeakService {
  Future<VpnIpInfo?> getPublicIpInfo() async {
    try {
      final response = await http
          .get(Uri.parse(
          'http://ip-api.com/json/?fields=status,country,countryCode,regionName,city,isp,org,as,query'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return VpnIpInfo(
            ip: data['query'] ?? 'Unknown',
            country: data['country'] ?? 'Unknown',
            countryCode: data['countryCode'] ?? '',
            city: data['city'] ?? 'Unknown',
            isp: data['isp'] ?? 'Unknown',
            org: data['org'] ?? 'Unknown',
          );
        }
      }
      return null;
    } catch (e) {
      print("VPN Leak Service Error: $e");
      return null;
    }
  }

  Future<DnsLeakResult> checkDnsLeak() async {
    const testDomain = 'example.com';
    final resolvers = <String, String?>{
      'Cloudflare (1.1.1.1)': null,
      'Google (8.8.8.8)': null,
    };

    try {
      final cfResponse = await http
          .get(
        Uri.parse(
            'https://cloudflare-dns.com/dns-query?name=$testDomain&type=A'),
        headers: {'Accept': 'application/dns-json'},
      )
          .timeout(const Duration(seconds: 5));

      if (cfResponse.statusCode == 200) {
        final data = jsonDecode(cfResponse.body);
        if (data['Status'] == 0 && data['Answer'] != null) {
          resolvers['Cloudflare (1.1.1.1)'] = 'OK';
        } else {
          resolvers['Cloudflare (1.1.1.1)'] = 'FAILED';
        }
      }
    } catch (_) {
      resolvers['Cloudflare (1.1.1.1)'] = 'ERROR';
    }

    try {
      final ggResponse = await http
          .get(
        Uri.parse('https://dns.google/resolve?name=$testDomain&type=A'),
      )
          .timeout(const Duration(seconds: 5));

      if (ggResponse.statusCode == 200) {
        final data = jsonDecode(ggResponse.body);
        if (data['Status'] == 0 && data['Answer'] != null) {
          resolvers['Google (8.8.8.8)'] = 'OK';
        } else {
          resolvers['Google (8.8.8.8)'] = 'FAILED';
        }
      }
    } catch (_) {
      resolvers['Google (8.8.8.8)'] = 'ERROR';
    }

    final okCount = resolvers.values.where((v) => v == 'OK').length;
    final isLeaking = okCount < resolvers.length;

    return DnsLeakResult(
      resolvers: resolvers,
      isLeaking: isLeaking,
      message: isLeaking
          ? 'Some DNS resolvers failed. Your queries may be intercepted by your ISP.'
          : 'Both DNS resolvers responded correctly. No DNS leak detected.',
    );
  }

  Future<bool> isVpnInterfaceActive() async {
    try {
      final interfaces = await NetworkInterface.list().timeout(
        const Duration(seconds: 3),
      );
      final vpnNames = ['tun', 'ppp', 'pptp', 'ipsec', 'tap', 'wireguard'];
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (vpnNames.any((v) => name.startsWith(v))) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}

class VpnIpInfo {
  final String ip;
  final String country;
  final String countryCode;
  final String city;
  final String isp;
  final String org;

  VpnIpInfo({
    required this.ip,
    required this.country,
    required this.countryCode,
    required this.city,
    required this.isp,
    required this.org,
  });
}

class DnsLeakResult {
  final Map<String, String?> resolvers;
  final bool isLeaking;
  final String message;

  DnsLeakResult({
    required this.resolvers,
    required this.isLeaking,
    required this.message,
  });
}