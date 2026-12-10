import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/custom_colors.dart';
import '../services/ip_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class IpCheckScreen extends StatefulWidget {
  const IpCheckScreen({super.key});

  @override
  State<IpCheckScreen> createState() => _IpCheckScreenState();
}

class _IpCheckScreenState extends State<IpCheckScreen> {
  final _ipController = TextEditingController();
  final _reputationService = IpReputationService();
  final _locationService = IpLocationService();

  bool _isLoading = false;
  bool _hasSearched = false;
  bool _isIpEmpty = true;

  int _abuseScore = 0;
  String _isp = '';
  int _totalReports = 0;
  String _countryName = '';
  String _city = '';
  double? _lat;
  double? _lon;

  int _requestId = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _checkIp() async {
    final ip = _ipController.text.trim();
    if (ip.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter an IP address.", type: 'warning');
      return;
    }

    FocusScope.of(context).unfocus();
    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _hasSearched = false;
      _countryName = '';
      _city = '';
      _lat = null;
      _lon = null;
    });

    try {
      final reputationData = await _reputationService.checkReputation(ip);
      final locationData = await _locationService.getLocation(ip);

      if (!mounted || _disposed || runId != _requestId) return;

      setState(() {
        _abuseScore = reputationData['abuseConfidenceScore'] ?? 0;
        _isp = reputationData['isp'] ?? 'Unknown';
        _totalReports = reputationData['totalReports'] ?? 0;

        if (locationData != null) {
          _countryName = locationData['country'] ?? 'Unknown';
          _city = locationData['city'] ?? '';
          _lat = locationData['lat'];
          _lon = locationData['lon'];
        }
        _hasSearched = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context, message: e.toString(), type: 'error');
    }
  }

  Future<void> _traceLocation() async {
    if (_lat == null || _lon == null) return;
    final Uri mapUri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$_lat,$_lon');
    if (!await launchUrl(mapUri, mode: LaunchMode.externalApplication)) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Could not open map app.", type: 'error');
    }
  }

  void _clearInput() {
    _ipController.clear();
    setState(() {
      _isIpEmpty = true;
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
          'IP REPUTATION',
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
          key: ValueKey('ip-check-loader'),
          state: LoaderState.loading,
        )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    final bool isDangerous = _abuseScore > 25;
    final Color statusColor = isDangerous
        ? SecureSphereColors.alertRed
        : SecureSphereColors.laserGreen;

    return SingleChildScrollView(
      key: const ValueKey('ip-check-content'),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Check if an IP address is associated with malicious activity and trace its location.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 24),
          _buildTextField(),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _checkIp,
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                foregroundColor: SecureSphereColors.inkBlack,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'CHECK IP',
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
            _buildResultCard(
              color: statusColor,
              score: _abuseScore,
              isDangerous: isDangerous,
              country: _countryName,
              city: _city,
              isp: _isp,
              reports: _totalReports,
            ),
            if (_lat != null && _lon != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _traceLocation,
                  icon: const Icon(
                    Icons.map,
                    color: SecureSphereColors.pacificBlue,
                  ),
                  label: const Text(
                    'TRACE LOCATION ON MAP',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: SecureSphereColors.pacificBlue,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTextField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'IP ADDRESS',
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.paleSlate,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _ipController,
          keyboardType: TextInputType.number,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
          onChanged: (value) => setState(() => _isIpEmpty = value.isEmpty),
          decoration: InputDecoration(
            hintText: 'e.g., 8.8.8.8',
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
            suffixIcon: _isIpEmpty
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
    required int score,
    required bool isDangerous,
    required String country,
    required String city,
    required String isp,
    required int reports,
  }) {
    final String locationDisplay =
    city.isNotEmpty ? '$city, $country' : country;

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
          const Text(
            'ABUSE CONFIDENCE SCORE',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            score.toString(),
            style: TextStyle(
              color: color,
              fontSize: 56,
              fontWeight: FontWeight.w900,
              fontFamily: 'Orbitron',
              height: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isDangerous ? 'HIGH RISK' : 'LOW RISK',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Divider(color: SecureSphereColors.paleSlate),
          const SizedBox(height: 16),
          _buildDetailRow(
            Icons.location_on,
            'Est. Location',
            locationDisplay,
          ),
          const SizedBox(height: 12),
          _buildDetailRow(Icons.router, 'ISP', isp),
          const SizedBox(height: 12),
          _buildDetailRow(
            Icons.report,
            'Total Reports',
            reports.toString(),
          ),
          const SizedBox(height: 20),
          Text(
            'Note: A score of 100 means the system is highly confident this IP is malicious, not that it has 100 reports.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
              fontSize: 10,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, color: SecureSphereColors.paleSlate, size: 16),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
              ),
            ),
          ],
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}