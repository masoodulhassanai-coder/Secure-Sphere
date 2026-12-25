import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/custom_colors.dart';
import '../widgets/smooth_page_route.dart';
import 'qr_scanner_screen.dart';

class QrResultScreen extends StatelessWidget {
  final String scannedData;
  final String resultType;
  final String category;

  const QrResultScreen({
    super.key,
    required this.scannedData,
    required this.resultType,
    required this.category,
  });

  Map<String, dynamic> _parseUpiData(String data) {
    String payeeName = "Unknown Recipient";
    String amount = "Not Specified";
    String upiId = "Unknown ID";
    bool isSuspicious = false;

    try {
      final uri = Uri.parse(data);
      final params = uri.queryParameters;

      if (params.containsKey('pa')) upiId = params['pa']!;
      if (params.containsKey('pn')) {
        payeeName = params['pn']!; // already decoded by queryParameters
      }
      if (params.containsKey('am')) amount = "₹${params['am']}";

      final lowerId = upiId.toLowerCase();
      final lowerName = payeeName.toLowerCase();
      const redFlags = [
        'refund',
        'cashback',
        'kyc',
        'help',
        'support',
        'prize',
        'lucky',
      ];

      for (final flag in redFlags) {
        if (lowerId.contains(flag) || lowerName.contains(flag)) {
          isSuspicious = true;
          break;
        }
      }
    } catch (_) {}
    return {
      'payeeName': payeeName,
      'upiId': upiId,
      'amount': amount,
      'isSuspicious': isSuspicious,
    };
  }

  Map<String, String> _parseWifiData(String data) {
    String ssid = "Unknown Network";
    String password = "No Password";
    String security = "Unknown";

    try {
      if (data.startsWith('WIFI:')) {
        final parts = data.substring(5).split(';');
        for (final part in parts) {
          if (part.startsWith('S:')) ssid = part.substring(2);
          if (part.startsWith('P:')) password = part.substring(2);
          if (part.startsWith('T:')) security = part.substring(2);
        }
      }
    } catch (_) {}
    return {'ssid': ssid, 'password': password, 'security': security};
  }

  Future<void> _launchUrl(BuildContext context) async {
    final Uri url = Uri.parse(scannedData);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open link.',
              style: TextStyle(fontFamily: 'Orbitron'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isSafe = resultType == 'safe';
    final bool isWifi = resultType == 'wifi_config';
    final bool isPayment = resultType == 'payment_code';
    final bool isProduct = resultType == 'product_code';

    final wifiData = isWifi ? _parseWifiData(scannedData) : null;
    final upiData = isPayment ? _parseUpiData(scannedData) : null;

    Color statusColor;
    IconData statusIcon;
    String statusTitle;
    String statusDesc;

    if (isPayment && upiData!['isSuspicious'] == true) {
      statusColor = SecureSphereColors.amber;
      statusIcon = Icons.gpp_maybe;
      statusTitle = 'SUSPICIOUS PAYMENT';
      statusDesc =
      'This payment ID contains keywords often used in scams. Be extremely careful.';
    } else {
      switch (resultType) {
        case 'malware':
          statusColor = SecureSphereColors.alertRed;
          statusIcon = Icons.bug_report;
          statusTitle = 'MALWARE DETECTED';
          statusDesc = 'This link leads to malware. Do NOT proceed.';
          break;
        case 'phishing':
          statusColor = SecureSphereColors.amber;
          statusIcon = Icons.phishing;
          statusTitle = 'PHISHING ALERT';
          statusDesc = 'This site tries to steal your credentials.';
          break;
        case 'unwanted_software':
          statusColor = SecureSphereColors.amber;
          statusIcon = Icons.warning;
          statusTitle = 'UNWANTED SOFTWARE';
          statusDesc = 'This link may lead to adware or harmful apps.';
          break;
        case 'suspicious_vt':
          statusColor = SecureSphereColors.alertRed;
          statusIcon = Icons.gpp_bad;
          statusTitle = 'SUSPICIOUS LINK';
          statusDesc =
          'Google had no record, but VirusTotal engines flagged this URL. Treat it as dangerous.';
          break;
        case 'ip_safe':
          statusColor = SecureSphereColors.amber;
          statusIcon = Icons.warning_amber_rounded;
          statusTitle = 'LIKELY SAFE (RAW IP)';
          statusDesc =
          'VirusTotal found no threats, but this URL uses a raw IP. Be cautious — legitimate services rarely do this.';
          break;
        case 'unknown_domain':
          statusColor = SecureSphereColors.amber;
          statusIcon = Icons.question_mark;
          statusTitle = 'UNVERIFIED DOMAIN';
          statusDesc =
          'Neither Google Safe Browsing nor VirusTotal has an established record of this URL. '
              'No one has verified it as safe. Treat it with caution.';
          break;
        case 'safe':
          statusColor = SecureSphereColors.amber;
          statusIcon = Icons.help_outline;
          statusTitle = 'NO KNOWN THREATS';
          statusDesc =
          'No threat was found, but this does NOT guarantee the site is safe. '
              'Brand-new phishing or malicious pages often are not listed yet.';
          break;
        case 'wifi_config':
          statusColor = SecureSphereColors.pacificBlue;
          statusIcon = Icons.wifi;
          statusTitle = 'WIFI NETWORK';
          statusDesc = 'Only join networks you trust.';
          break;
        case 'payment_code':
          statusColor = SecureSphereColors.pacificBlue;
          statusIcon = Icons.payments;
          statusTitle = 'PAYMENT REQUEST';
          statusDesc = 'Verify the recipient details below before paying.';
          break;
        case 'contact_card':
          statusColor = SecureSphereColors.pacificBlue;
          statusIcon = Icons.contact_page;
          statusTitle = 'CONTACT CARD';
          statusDesc = 'This contains contact info.';
          break;
        case 'communication_data':
          statusColor = SecureSphereColors.pacificBlue;
          statusIcon = Icons.message;
          statusTitle = 'COMMUNICATION';
          statusDesc = 'This is an email or phone link.';
          break;
        case 'product_code':
          statusColor = SecureSphereColors.pacificBlue;
          statusIcon = Icons.qr_code;
          statusTitle = 'PRODUCT BARCODE';
          statusDesc = 'This is a standard retail product code.';
          break;
        case 'plain_text':
          statusColor = SecureSphereColors.paleSlate;
          statusIcon = Icons.text_fields;
          statusTitle = 'TEXT DATA';
          statusDesc = 'This contains plain text.';
          break;
        case 'error':
          statusColor = SecureSphereColors.alertRed;
          statusIcon = Icons.error_outline;
          statusTitle = 'CHECK FAILED';
          statusDesc = 'Could not connect to server.';
          break;
        default:
          statusColor = SecureSphereColors.paleSlate;
          statusIcon = Icons.help_outline;
          statusTitle = 'UNKNOWN RESULT';
          statusDesc = 'Could not classify this scan. Treat it with caution.';
      }
    }

    final bool canOpen = isSafe;

    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'SCAN RESULT',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            color: SecureSphereColors.white,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close, color: SecureSphereColors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor.withValues(alpha: 0.1),
                  border: Border.all(color: statusColor, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: statusColor.withValues(alpha: 0.2),
                      blurRadius: 30,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Icon(statusIcon, color: statusColor, size: 80),
              ),
              const SizedBox(height: 32),
              Text(
                statusTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: statusColor,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                statusDesc,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 40),

              if (isWifi && wifiData != null) ...[
                _buildInfoCard(title: 'NETWORK DETAILS', rows: [
                  _buildInfoRow(
                    Icons.wifi,
                    'Network Name',
                    wifiData['ssid']!,
                  ),
                  _buildInfoRow(
                    Icons.lock,
                    'Password',
                    wifiData['password']!,
                  ),
                  _buildInfoRow(
                    Icons.security,
                    'Security',
                    wifiData['security']!,
                  ),
                ]),
              ] else if (isPayment && upiData != null) ...[
                _buildInfoCard(title: 'PAYMENT DETAILS', rows: [
                  _buildInfoRow(
                    Icons.person,
                    'Payee Name',
                    upiData['payeeName']!,
                  ),
                  _buildInfoRow(
                    Icons.account_balance,
                    'UPI ID',
                    upiData['upiId']!,
                  ),
                  _buildInfoRow(
                    Icons.currency_rupee,
                    'Amount',
                    upiData['amount']!,
                  ),
                ]),
              ] else if (isProduct) ...[
                _buildInfoCard(title: 'PRODUCT DETAILS', rows: [
                  _buildInfoRow(
                    Icons.numbers,
                    'Barcode Number',
                    scannedData,
                  ),
                ]),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SecureSphereColors.prussianBlue
                        .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SCANNED DATA:',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        scannedData,
                        style: const TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.white,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 48),

              if (category == 'url')
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: canOpen ? () => _launchUrl(context) : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canOpen
                          ? SecureSphereColors.pacificBlue
                          : SecureSphereColors.alertRed.withValues(alpha: 0.3),
                      foregroundColor: SecureSphereColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      canOpen ? 'OPEN LINK' : 'BLOCKED FOR SAFETY',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: canOpen
                            ? Colors.white
                            : SecureSphereColors.alertRed,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    SmoothPageRoute(
                      builder: (context) => const QrScannerScreen(),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: SecureSphereColors.paleSlate,
                      width: 1.5,
                    ),
                    foregroundColor: SecureSphereColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'SCAN ANOTHER',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({required String title, required List<Widget> rows}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.pacificBlue,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          ...rows.expand((row) => [row, const SizedBox(height: 16)]).toList()
            ..removeLast(),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: SecureSphereColors.paleSlate, size: 20),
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
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                value,
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}