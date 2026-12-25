import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../widgets/custom_alert.dart';

class SslCheckerScreen extends StatefulWidget {
  const SslCheckerScreen({super.key});

  @override
  State<SslCheckerScreen> createState() => _SslCheckerScreenState();
}

class _SslCheckerScreenState extends State<SslCheckerScreen> {
  final _urlController = TextEditingController();
  bool _isLoading = false;
  _SslResult? _result;

  int _requestId = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _checkSsl() async {
    String input = _urlController.text.trim();
    if (input.isEmpty) {
      CustomAlert.show(context, message: "Please enter a domain.", type: 'warning');
      return;
    }

    if (!input.startsWith('https://')) {
      input = 'https://$input';
    }

    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _result = null;
    });

    HttpClient? client;
    try {
      final uri = Uri.parse(input);
      client = HttpClient(context: SecurityContext.defaultContext);
      final request = await client.getUrl(uri);
      final response = await request.close();

      if (!mounted || _disposed || runId != _requestId) return;

      final cert = response.certificate;

      if (cert != null) {
        final now = DateTime.now();
        final daysLeft = cert.endValidity.difference(now).inDays;

        setState(() {
          _result = _SslResult(
            domain: uri.host,
            subject: _parseName(cert.subject),
            issuer: _parseIssuer(cert.issuer),
            validFrom: cert.startValidity,
            validUntil: cert.endValidity,
            daysLeft: daysLeft,
            isExpired: daysLeft < 0,
            isExpiringSoon: daysLeft >= 0 && daysLeft < 30,
          );
        });
      } else {
        CustomAlert.show(context, message: "Could not retrieve certificate.", type: 'error');
      }
    } on HandshakeException catch (_) {
      if (!mounted || _disposed || runId != _requestId) return;
      CustomAlert.show(
        context,
        message: "The site's SSL certificate is invalid, expired, or not trusted.",
        type: 'error',
      );
    } on SocketException catch (_) {
      if (!mounted || _disposed || runId != _requestId) return;
      CustomAlert.show(
        context,
        message: "Could not reach the domain. Check the URL and your network.",
        type: 'error',
      );
    } on FormatException catch (_) {
      if (!mounted || _disposed || runId != _requestId) return;
      CustomAlert.show(context, message: "Invalid URL format.", type: 'error');
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      CustomAlert.show(context, message: "Unexpected error: $e", type: 'error');
    } finally {
      client?.close(force: true);
      if (mounted && !_disposed && runId == _requestId) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _parseName(String raw) {
    final cnMatch = RegExp(r'CN=([^,]+)').firstMatch(raw);
    final oMatch = RegExp(r'O=([^,]+)').firstMatch(raw);

    final cn = cnMatch?.group(1)?.trim();
    final org = oMatch?.group(1)?.trim();

    if (cn != null && org != null) return '$cn ($org)';
    if (cn != null) return cn;
    if (org != null) return org;
    return raw;
  }

  String _parseIssuer(String raw) {
    final oMatch = RegExp(r'O=([^,]+)').firstMatch(raw);
    final cnMatch = RegExp(r'CN=([^,]+)').firstMatch(raw);

    final org = oMatch?.group(1)?.trim();
    final cn = cnMatch?.group(1)?.trim();

    if (org != null && cn != null) return '$org — $cn';
    if (org != null) return org;
    if (cn != null) return cn;
    return raw;
  }

  // 👇 Full screen loading overlay
  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.85),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                color: SecureSphereColors.pacificBlue,
                strokeWidth: 3,
              ),
              const SizedBox(height: 24),
              Text(
                'Connecting to server...\nFetching SSL certificate',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white.withValues(alpha: 0.9),
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'SSL CHECKER',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      // 👇 Wrapped in Stack for the overlay
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter a domain to inspect its SSL/TLS certificate.',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  enabled: !_isLoading, // Disable while checking
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                  ),
                  onSubmitted: (_) => _checkSsl(),
                  decoration: InputDecoration(
                    hintText: 'e.g., google.com',
                    hintStyle: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
                    ),
                    filled: true,
                    fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: SecureSphereColors.pacificBlue,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _checkSsl,
                    icon: const Icon(
                      Icons.security,
                      color: SecureSphereColors.inkBlack,
                    ),
                    label: const Text(
                      'CHECK CERTIFICATE',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        fontWeight: FontWeight.bold,
                        color: SecureSphereColors.inkBlack,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SecureSphereColors.pacificBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (_result != null) _buildResultCard(_result!),
              ],
            ),
          ),

          // 👇 The overlay
          if (_isLoading) _buildLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildResultCard(_SslResult r) {
    final Color statusColor;
    final IconData statusIcon;
    final String statusLabel;
    final String statusMessage;

    if (r.isExpired) {
      statusColor = Colors.redAccent;
      statusIcon = Icons.error;
      statusLabel = 'EXPIRED';
      statusMessage = 'This certificate has expired. The site is not secure.';
    } else if (r.isExpiringSoon) {
      statusColor = Colors.amber;
      statusIcon = Icons.warning_amber_rounded;
      statusLabel = 'EXPIRING SOON';
      statusMessage = 'Certificate expires in ${r.daysLeft} days. Renew soon.';
    } else {
      statusColor = Colors.greenAccent;
      statusIcon = Icons.verified_user;
      statusLabel = 'VALID';
      statusMessage = 'Certificate is valid for ${r.daysLeft} more days.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.4),
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(statusIcon, color: statusColor, size: 48),
              const SizedBox(height: 12),
              Text(
                statusLabel,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: statusColor,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                statusMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: statusColor.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildInfoCard(icon: Icons.language, label: 'DOMAIN', value: r.domain),
        const SizedBox(height: 10),
        _buildInfoCard(icon: Icons.badge, label: 'ISSUED TO', value: r.subject),
        const SizedBox(height: 10),
        _buildInfoCard(icon: Icons.verified_outlined, label: 'ISSUED BY', value: r.issuer),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.calendar_today, color: SecureSphereColors.paleSlate, size: 16),
                  const SizedBox(width: 8),
                  const Text(
                    'VALIDITY PERIOD',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildDateRow('From', r.validFrom, Colors.greenAccent),
              const SizedBox(height: 8),
              _buildDateRow('Until', r.validUntil, statusColor),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, color: Colors.amber, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'A valid certificate means the site uses HTTPS and encrypts your traffic. Always check the domain name matches what you expect.',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.amber.withValues(alpha: 0.9),
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: SecureSphereColors.pacificBlue, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateRow(String label, DateTime dt, Color color) {
    final formatted =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return Row(
      children: [
        SizedBox(
          width: 50,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 12,
            ),
          ),
        ),
        Icon(Icons.arrow_forward, color: color, size: 12),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            formatted,
            style: TextStyle(
              fontFamily: 'monospace',
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _SslResult {
  final String domain;
  final String subject;
  final String issuer;
  final DateTime validFrom;
  final DateTime validUntil;
  final int daysLeft;
  final bool isExpired;
  final bool isExpiringSoon;

  _SslResult({
    required this.domain,
    required this.subject,
    required this.issuer,
    required this.validFrom,
    required this.validUntil,
    required this.daysLeft,
    required this.isExpired,
    required this.isExpiringSoon,
  });
}