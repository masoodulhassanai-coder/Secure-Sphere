import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import '../theme/custom_colors.dart';
import '../services/cve_service.dart';
import '../widgets/custom_loader.dart';

class CveDetailsScreen extends StatefulWidget {
  final String cveId;
  const CveDetailsScreen({super.key, required this.cveId});

  @override
  State<CveDetailsScreen> createState() => _CveDetailsScreenState();
}

class _CveDetailsScreenState extends State<CveDetailsScreen> {
  final _cveService = CveService();
  bool _isLoading = true;
  Map<String, dynamic>? _data;

  int _loadId = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    super.dispose();
  }

  Future<void> _loadDetails() async {
    final runId = ++_loadId;

    final data = await _cveService.getCveById(widget.cveId);

    if (!mounted || _disposed || runId != _loadId) return;

    setState(() {
      _data = data;
      _isLoading = false;
    });
  }

  Color _getSeverityColor(double score) {
    if (score >= 9.0) return const Color(0xFFD32F2F);
    if (score >= 7.0) return const Color(0xFFF57C00);
    if (score >= 4.0) return const Color(0xFFFFC107);
    if (score > 0) return const Color(0xFF388E3C);
    return SecureSphereColors.paleSlate;
  }

  String _getSeverityLabel(double score, String apiSeverity) {
    if (score >= 9.0) return 'CRITICAL';
    if (score >= 7.0) return 'HIGH';
    if (score >= 4.0) return 'MEDIUM';
    if (score > 0) return 'LOW';
    return apiSeverity.toUpperCase();
  }

  Future<void> _launchUrl(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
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

  String _formatDate(String dateStr) {
    if (dateStr == 'Unknown') return 'Unknown';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('MMM dd, yyyy').format(date.toLocal());
    } catch (e) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      // CustomLoader already returns its own Scaffold — no wrapper needed.
      return const CustomLoader(
        key: ValueKey('cve-details-loader'),
        state: LoaderState.loading,
      );
    }

    if (_data == null) {
      return Scaffold(
        key: const ValueKey('cve-details-error'),
        backgroundColor: SecureSphereColors.inkBlack,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: SecureSphereColors.white),
        ),
        body: const Center(
          child: Text(
            'Failed to load details.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
            ),
          ),
        ),
      );
    }

    final double score = (_data!['score'] as num).toDouble();
    final String apiSeverity = _data!['severity'] ?? 'UNKNOWN';

    final String finalSeverity = _getSeverityLabel(score, apiSeverity);
    final Color color = _getSeverityColor(score);

    return Scaffold(
      key: const ValueKey('cve-details-content'),
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.cveId,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Banner: Score & Severity
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: color.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SEVERITY',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        finalSeverity,
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: color,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'CVSS SCORE',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        score.toString(),
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: color,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Info Box: Date & Vector
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow(
                    'Published',
                    _formatDate(_data!['published']),
                  ),
                  const Divider(color: SecureSphereColors.paleSlate),
                  _buildInfoRow('Vector', _data!['vector'] ?? 'N/A'),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Description
            const Text(
              'DESCRIPTION',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _data!['description'],
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.white,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 32),

            // References
            const Text(
              'REFERENCES',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            if ((_data!['references'] as List).isEmpty)
              const Text(
                'No references available.',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 13,
                ),
              )
            else
              ...(_data!['references'] as List).map(
                    (ref) => GestureDetector(
                  onTap: () => _launchUrl(ref.toString()),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SecureSphereColors.prussianBlue
                          .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.link,
                          color: SecureSphereColors.pacificBlue,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ref.toString(),
                            style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.pacificBlue,
                              fontSize: 12,
                              decoration: TextDecoration.underline,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}