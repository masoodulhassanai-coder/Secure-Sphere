import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../services/qr_api_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class UrlScannerScreen extends StatefulWidget {
  const UrlScannerScreen({super.key});

  @override
  State<UrlScannerScreen> createState() => _UrlScannerScreenState();
}

class _UrlScannerScreenState extends State<UrlScannerScreen> {
  final _urlController = TextEditingController();
  final _apiService = QrApiService();

  bool _isLoading = false;
  bool _hasSearched = false;
  bool _isUrlEmpty = true;
  String _resultType = 'safe';

  int _requestId = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _checkUrl() async {
    final normalized = QrApiService.normalizeUrl(_urlController.text);
    if (normalized == null) {
      CustomAlert.show(context,
          message: "Please enter a valid URL.", type: 'warning');
      return;
    }

    FocusScope.of(context).unfocus();
    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _hasSearched = false;
    });

    try {
      final result = await _apiService.checkUrlSafetyCombined(normalized);
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() {
        _resultType = result;
        _hasSearched = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context, message: e.toString(), type: 'error');
    }
  }

  void _clearInput() {
    _urlController.clear();
    setState(() {
      _isUrlEmpty = true;
      _hasSearched = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'URL SCANNER',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _isLoading
            ? const CustomLoader(
          key: ValueKey('url-scanner-loader'),
          state: LoaderState.loading,
        )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('url-scanner-content'),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Check if a suspicious link is safe before you click it. '
                'Domains go through Google Safe Browsing, then VirusTotal. '
                'Raw IPs go straight to VirusTotal.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          _buildTextField(
            label: 'WEBSITE URL',
            hint: 'e.g., example.com or 1.2.3.4',
            controller: _urlController,
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _checkUrl,
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                foregroundColor: SecureSphereColors.inkBlack,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'SCAN URL',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
          if (_hasSearched) ...[
            if (_resultType == 'safe') ...[
              _buildResultCard(
                color: SecureSphereColors.amber,
                icon: Icons.help_outline,
                title: 'NO KNOWN THREATS',
                description:
                'Google Safe Browsing and VirusTotal have no record of this '
                    'URL being malicious. This does NOT guarantee the site is safe '
                    '— brand-new phishing or malicious pages often are not listed '
                    'yet. Proceed cautiously.',
              ),
            ] else if (_resultType == 'unknown_domain') ...[
              _buildResultCard(
                color: SecureSphereColors.amber,
                icon: Icons.question_mark,
                title: 'UNVERIFIED DOMAIN',
                description:
                'Neither Google Safe Browsing nor VirusTotal has an established '
                    'record of this URL. That is common for new or low-traffic '
                    'sites, but it also means no one has verified it as safe. '
                    'Treat it with caution — especially if it asks for '
                    'credentials, payment, or downloads.',
              ),
            ] else if (_resultType == 'malware') ...[
              _buildResultCard(
                color: SecureSphereColors.alertRed,
                icon: Icons.bug_report,
                title: 'MALWARE DETECTED',
                description:
                'This link leads to a website that distributes malicious '
                    'software. Do NOT proceed.',
              ),
            ] else if (_resultType == 'phishing') ...[
              _buildResultCard(
                color: SecureSphereColors.amber,
                icon: Icons.phishing,
                title: 'PHISHING ALERT',
                description:
                'This is a deceptive website trying to steal your credentials. '
                    'Do NOT proceed.',
              ),
            ] else if (_resultType == 'unwanted_software') ...[
              _buildResultCard(
                color: SecureSphereColors.amber,
                icon: Icons.warning,
                title: 'UNWANTED SOFTWARE',
                description:
                'This link may lead to adware or potentially harmful '
                    'applications. Proceed with caution.',
              ),
            ] else if (_resultType == 'suspicious_vt') ...[
              _buildResultCard(
                color: SecureSphereColors.alertRed,
                icon: Icons.gpp_bad,
                title: 'SUSPICIOUS LINK',
                description:
                'Google had no record, but VirusTotal engines flagged this URL '
                    'as malicious. Treat it as dangerous — do NOT open.',
              ),
            ] else if (_resultType == 'ip_safe') ...[
              _buildResultCard(
                color: SecureSphereColors.amber,
                icon: Icons.warning_amber_rounded,
                title: 'LIKELY SAFE (RAW IP)',
                description:
                'VirusTotal found no threats, but this URL uses a raw IP address '
                    'instead of a domain. Legitimate services rarely do this — '
                    'treat it as suspicious. Only proceed if you trust the source.',
              ),
            ] else ...[
              _buildResultCard(
                color: SecureSphereColors.paleSlate,
                icon: Icons.error_outline,
                title: 'CHECK FAILED',
                description:
                'Could not check the URL. Please check your internet connection '
                    'or try again later.',
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.paleSlate,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
          onChanged: (value) {
            setState(() => _isUrlEmpty = value.isEmpty);
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
              fontSize: 14,
            ),
            filled: true,
            fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
            contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: SecureSphereColors.pacificBlue,
                width: 1.5,
              ),
            ),
            suffixIcon: _isUrlEmpty
                ? null
                : IconButton(
              icon: const Icon(
                Icons.clear,
                color: SecureSphereColors.paleSlate,
              ),
              onPressed: _clearInput,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultCard({
    required Color color,
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 50),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}