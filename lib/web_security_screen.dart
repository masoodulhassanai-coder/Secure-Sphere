import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../theme/custom_colors.dart';
import '../services/websec_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class WebSecurityScreen extends StatefulWidget {
  const WebSecurityScreen({super.key});

  @override
  State<WebSecurityScreen> createState() => _WebSecurityScreenState();
}

class _WebSecurityScreenState extends State<WebSecurityScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'WEBSITE SECURITY',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: SecureSphereColors.pacificBlue,
          labelColor: SecureSphereColors.pacificBlue,
          unselectedLabelColor: SecureSphereColors.paleSlate,
          labelStyle: const TextStyle(
            fontFamily: 'Orbitron',
            fontWeight: FontWeight.bold,
            fontSize: 11,
            letterSpacing: 0.8,
          ),
          tabs: const [
            Tab(text: 'AUDIT', icon: Icon(Icons.security, size: 18)),
            Tab(text: 'HEADERS', icon: Icon(Icons.code, size: 18)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _AuditTab(),
          _HeadersTab(),
        ],
      ),
    );
  }
}

// ==========================================
// TAB 1: WEBSITE AUDIT
// ==========================================
class _AuditTab extends StatefulWidget {
  const _AuditTab();

  @override
  State<_AuditTab> createState() => _AuditTabState();
}

class _AuditTabState extends State<_AuditTab>
    with AutomaticKeepAliveClientMixin {
  final _domainController = TextEditingController();
  final _webSecService = WebSecService();

  bool _isLoading = false;
  bool _hasSearched = false;
  bool _isDomainEmpty = true;

  String _tlsGrade = 'N/A';
  String _headersGrade = 'N/A';
  List<Map<String, dynamic>> _findings = [];

  int _requestId = 0;
  bool _disposed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _domainController.dispose();
    super.dispose();
  }

  Future<void> _scanWebsite() async {
    String host = _domainController.text.trim();
    host = host
        .replaceAll('https://', '')
        .replaceAll('http://', '')
        .split('/')
        .first;

    if (host.isEmpty || !host.contains('.')) {
      CustomAlert.show(context,
          message: "Please enter a valid domain.", type: 'warning');
      return;
    }

    FocusScope.of(context).unfocus();
    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _hasSearched = false;
      _findings = [];
    });

    try {
      final data = await _webSecService.scanWebsite(host);
      if (!mounted || _disposed || runId != _requestId) return;

      if (data != null) {
        setState(() {
          _tlsGrade = (data['tlsGrade'] ?? 'N/A').toString();
          _headersGrade = (data['headersGrade'] ?? 'N/A').toString();
          _findings =
          List<Map<String, dynamic>>.from((data['findings'] as List?) ?? []);
          _hasSearched = true;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context, message: e.toString(), type: 'error');
    }
  }

  void _clearInput() {
    _domainController.clear();
    setState(() {
      _isDomainEmpty = true;
      _hasSearched = false;
      _findings = [];
    });
  }

  bool _isGradeGood(String g) => g.startsWith('A') || g.startsWith('B');
  bool _isGradeBad(String g) =>
      g.startsWith('D') || g.startsWith('F') || g.startsWith('T');
  bool _isGradeNA(String g) => g == 'N/A' || g.isEmpty || g == '-';

  Color _getGradeColor(String grade) {
    if (_isGradeNA(grade)) return SecureSphereColors.paleSlate;
    if (grade.startsWith('A')) return SecureSphereColors.laserGreen;
    if (grade.startsWith('B') || grade.startsWith('C')) {
      return SecureSphereColors.amber;
    }
    if (grade.startsWith('D') ||
        grade.startsWith('F') ||
        grade.startsWith('T')) {
      return SecureSphereColors.alertRed;
    }
    return SecureSphereColors.paleSlate;
  }

  String _getGradeMeaning(String grade) {
    if (_isGradeNA(grade)) return 'Not evaluated by scanner';
    if (grade.startsWith('A')) return 'Excellent configuration';
    if (grade.startsWith('B')) return 'Good, minor improvements possible';
    if (grade.startsWith('C')) return 'Weak — outdated protocols or ciphers';
    if (grade.startsWith('D')) return 'Poor — significant weaknesses';
    if (grade.startsWith('F')) return 'Failing — critical protections missing';
    if (grade.startsWith('T')) return 'Untrusted certificate';
    return 'Could not evaluate';
  }

  IconData _getGradeIcon(String grade) {
    if (_isGradeNA(grade)) return Icons.help_outline;
    if (_isGradeGood(grade)) return Icons.check_circle;
    if (grade.startsWith('C')) return Icons.info;
    return Icons.cancel;
  }

  Color _getSeverityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
        return const Color(0xFFD32F2F);
      case 'high':
        return SecureSphereColors.alertRed;
      case 'medium':
        return SecureSphereColors.amber;
      case 'low':
        return SecureSphereColors.pacificBlue;
      default:
        return SecureSphereColors.paleSlate;
    }
  }

  IconData _getSeverityIcon(String severity) {
    switch (severity.toLowerCase()) {
      case 'critical':
      case 'high':
        return Icons.gpp_bad;
      case 'medium':
        return Icons.warning_amber_rounded;
      case 'low':
        return Icons.info_outline;
      default:
        return Icons.info_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _isLoading
          ? const CustomLoader(
        key: ValueKey('audit-loader'),
        state: LoaderState.loading,
      )
          : _buildContent(),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('audit-content'),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Audit a website\'s TLS configuration and HTTP security headers.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          _buildTextField(),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _scanWebsite,
              icon: const Icon(
                Icons.security,
                color: SecureSphereColors.inkBlack,
              ),
              label: const Text(
                'RUN SECURITY AUDIT',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                foregroundColor: SecureSphereColors.inkBlack,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 40),
          if (_hasSearched) ...[
            _buildOverallPosture(),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: _buildGradeCard(
                    'TLS GRADE',
                    _tlsGrade,
                    _getGradeColor(_tlsGrade),
                    _getGradeMeaning(_tlsGrade),
                    _getGradeIcon(_tlsGrade),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildGradeCard(
                    'HEADERS GRADE',
                    _headersGrade,
                    _getGradeColor(_headersGrade),
                    _getGradeMeaning(_headersGrade),
                    _getGradeIcon(_headersGrade),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'SECURITY FINDINGS',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _findings.isEmpty
                        ? SecureSphereColors.laserGreen.withValues(alpha: 0.15)
                        : SecureSphereColors.alertRed.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${_findings.length}',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: _findings.isEmpty
                          ? SecureSphereColors.laserGreen
                          : SecureSphereColors.alertRed,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_findings.isEmpty)
              _buildNoIssuesCard()
            else
              ..._findings.map(_buildFindingCard).toList(),
            const SizedBox(height: 32),
            _buildDisclaimer(),
          ],
        ],
      ),
    );
  }

  Widget _buildOverallPosture() {
    final tlsGood = _isGradeGood(_tlsGrade);
    final headersGood = _isGradeGood(_headersGrade);
    final hasCritical = _findings.any((f) {
      final s = (f['severity'] ?? '').toString().toLowerCase();
      return s == 'critical' || s == 'high';
    });

    Color color;
    IconData icon;
    String title;
    String subtitle;

    if (hasCritical || (_isGradeBad(_tlsGrade) && _isGradeBad(_headersGrade))) {
      color = SecureSphereColors.alertRed;
      icon = Icons.gpp_bad;
      title = 'HIGH RISK';
      subtitle = 'Serious weaknesses found. Review the findings below.';
    } else if ((!_isGradeNA(_tlsGrade) && !tlsGood) ||
        (!_isGradeNA(_headersGrade) && !headersGood) ||
        _findings.isNotEmpty) {
      color = SecureSphereColors.amber;
      icon = Icons.warning_amber_rounded;
      title = 'NEEDS IMPROVEMENT';
      subtitle = 'Some hardening opportunities were identified.';
    } else if (_isGradeNA(_tlsGrade) && _isGradeNA(_headersGrade)) {
      color = SecureSphereColors.paleSlate;
      icon = Icons.help_outline;
      title = 'INCONCLUSIVE';
      subtitle = 'The scanner could not fully evaluate this site.';
    } else {
      color = SecureSphereColors.laserGreen;
      icon = Icons.verified_user;
      title = 'WELL CONFIGURED';
      subtitle = 'No major weaknesses were detected.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradeCard(
      String title,
      String grade,
      Color color,
      String meaning,
      IconData icon,
      ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    grade,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: color,
                      fontSize: _isGradeNA(grade) ? 28 : 44,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Icon(icon, color: color, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            meaning,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 10,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoIssuesCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: SecureSphereColors.laserGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: SecureSphereColors.laserGreen.withValues(alpha: 0.5),
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.check_circle,
            color: SecureSphereColors.laserGreen,
            size: 32,
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NO ISSUES DETECTED',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.laserGreen,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'This site follows security best practices.',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFindingCard(Map<String, dynamic> finding) {
    final severity = (finding['severity'] ?? 'info').toString();
    final color = _getSeverityColor(severity);
    final icon = _getSeverityIcon(severity);
    final title = finding['title']?.toString() ?? 'Issue';
    final description = finding['description']?.toString() ?? '';
    final remediation = finding['remediation']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(10),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    severity.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: color,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (description.isNotEmpty) ...[
                  const Text(
                    'WHY IT MATTERS',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
                if (remediation.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'HOW TO FIX',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.laserGreen,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SecureSphereColors.inkBlack,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: SecureSphereColors.laserGreen
                            .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      remediation,
                      style: const TextStyle(
                        color: SecureSphereColors.laserGreen,
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
            size: 18,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Note: Large sites like Google may lower their grade for compatibility with legacy clients. Focus on the individual findings rather than the overall grade.',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
                fontSize: 11,
                height: 1.4,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DOMAIN NAME',
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.paleSlate,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _domainController,
          keyboardType: TextInputType.url,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
          onChanged: (value) => setState(() => _isDomainEmpty = value.isEmpty),
          decoration: InputDecoration(
            hintText: 'e.g., github.com',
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
            suffixIcon: _isDomainEmpty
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
}

// ==========================================
// TAB 2: HTTP HEADER ANALYZER
// ==========================================
class _HeadersTab extends StatefulWidget {
  const _HeadersTab();

  @override
  State<_HeadersTab> createState() => _HeadersTabState();
}

class _HeadersTabState extends State<_HeadersTab>
    with AutomaticKeepAliveClientMixin {
  final _urlController = TextEditingController();

  bool _isLoading = false;
  String? _error;
  Map<String, String> _headers = {};
  int _securityScore = 0;
  List<Map<String, dynamic>> _checks = [];
  bool _showRawHeaders = false;

  int _requestId = 0;
  bool _disposed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _analyzeHeaders() async {
    String input = _urlController.text.trim();
    if (input.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter a URL.", type: 'warning');
      return;
    }
    if (!input.startsWith('http://') && !input.startsWith('https://')) {
      input = 'https://$input';
    }

    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _error = null;
      _headers = {};
      _checks = [];
      _securityScore = 0;
      _showRawHeaders = false;
    });

    try {
      final uri = Uri.parse(input);
      final response = await http
          .get(uri, headers: {'User-Agent': 'Mozilla/5.0'})
          .timeout(const Duration(seconds: 15));

      if (!mounted || _disposed || runId != _requestId) return;

      final headers = <String, String>{};
      response.headers.forEach((k, v) => headers[k.toLowerCase()] = v);

      final checks = _analyzeSecurityHeaders(headers);
      final score = _computeScore(checks);

      setState(() {
        _headers = headers;
        _checks = checks;
        _securityScore = score;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() {
        _isLoading = false;
        _error =
        "Could not connect to this site. Check the URL and your connection.";
      });
    }
  }

  List<Map<String, dynamic>> _analyzeSecurityHeaders(
      Map<String, String> headers) {
    return [
      {
        'name': 'Strict-Transport-Security',
        'short': 'HSTS',
        'present': headers.containsKey('strict-transport-security'),
        'value': headers['strict-transport-security'] ?? '',
        'description':
        'Forces browsers to always use HTTPS. Prevents SSL-stripping attacks.',
        'severity': 'HIGH',
        'category': 'Transport Security',
      },
      {
        'name': 'Content-Security-Policy',
        'short': 'CSP',
        'present': headers.containsKey('content-security-policy'),
        'value': headers['content-security-policy'] ?? '',
        'description':
        'Restricts where scripts, styles, and resources can load from. Blocks XSS.',
        'severity': 'HIGH',
        'category': 'Content Security',
      },
      {
        'name': 'X-Frame-Options',
        'short': 'X-Frame',
        'present': headers.containsKey('x-frame-options'),
        'value': headers['x-frame-options'] ?? '',
        'description':
        'Prevents clickjacking by blocking the site from being embedded in iframes.',
        'severity': 'MEDIUM',
        'category': 'Clickjacking Protection',
      },
      {
        'name': 'X-Content-Type-Options',
        'short': 'No-Sniff',
        'present': headers.containsKey('x-content-type-options'),
        'value': headers['x-content-type-options'] ?? '',
        'description':
        'Stops browsers from MIME-type sniffing. Prevents some XSS attacks.',
        'severity': 'MEDIUM',
        'category': 'Content Protection',
      },
      {
        'name': 'Referrer-Policy',
        'short': 'Referrer',
        'present': headers.containsKey('referrer-policy'),
        'value': headers['referrer-policy'] ?? '',
        'description':
        'Controls how much referral information is sent to other sites.',
        'severity': 'LOW',
        'category': 'Privacy',
      },
      {
        'name': 'Permissions-Policy',
        'short': 'Permissions',
        'present': headers.containsKey('permissions-policy') ||
            headers.containsKey('feature-policy'),
        'value': headers['permissions-policy'] ??
            headers['feature-policy'] ??
            '',
        'description':
        'Restricts access to browser features like camera, mic, and geolocation.',
        'severity': 'LOW',
        'category': 'Feature Control',
      },
    ];
  }

  int _computeScore(List<Map<String, dynamic>> checks) {
    int score = 0;
    int maxScore = 0;
    for (final check in checks) {
      final severity = check['severity'] as String;
      final weight = severity == 'HIGH' ? 30 : (severity == 'MEDIUM' ? 15 : 5);
      maxScore += weight;
      if (check['present'] == true) score += weight;
    }
    return maxScore > 0 ? (score * 100 / maxScore).round() : 0;
  }

  Color _getScoreColor(int score) {
    if (score >= 70) return Colors.greenAccent;
    if (score >= 40) return Colors.amber;
    return Colors.redAccent;
  }

  String _getScoreLabel(int score) {
    if (score >= 70) return 'WELL SECURED';
    if (score >= 40) return 'PARTIALLY SECURED';
    return 'POORLY SECURED';
  }

  IconData _getScoreIcon(int score) {
    if (score >= 70) return Icons.verified_user;
    if (score >= 40) return Icons.warning_amber_rounded;
    return Icons.gpp_bad;
  }

  Color _getSeverityColor(String severity) {
    switch (severity) {
      case 'HIGH':
        return Colors.redAccent;
      case 'MEDIUM':
        return Colors.amber;
      case 'LOW':
        return Colors.blueAccent;
      default:
        return Colors.grey;
    }
  }

  Future<void> _copyAllHeaders() async {
    final text = _headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "Headers copied!", type: 'success');
  }

  void _reset() {
    setState(() {
      _urlController.clear();
      _headers = {};
      _checks = [];
      _securityScore = 0;
      _error = null;
      _showRawHeaders = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Inspect the security headers a website sends. Missing headers expose visitors to attacks.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'WEBSITE URL',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _urlController,
            keyboardType: TextInputType.url,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
            ),
            onSubmitted: (_) => _analyzeHeaders(),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'e.g., github.com',
              hintStyle: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                fontSize: 14,
              ),
              filled: true,
              fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: SecureSphereColors.pacificBlue,
                  width: 1.5,
                ),
              ),
              suffixIcon: _urlController.text.isNotEmpty
                  ? IconButton(
                icon: const Icon(
                  Icons.close,
                  color: SecureSphereColors.paleSlate,
                  size: 18,
                ),
                onPressed: _reset,
              )
                  : null,
            ),
          ),
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _analyzeHeaders,
              icon: const Icon(
                Icons.analytics_outlined,
                color: SecureSphereColors.inkBlack,
              ),
              label: Text(
                _isLoading ? 'ANALYZING...' : 'ANALYZE HEADERS',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: SecureSphereColors.inkBlack,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          if (_error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border:
                Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.redAccent,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_checks.isNotEmpty) ...[
            _buildScoreCard(),
            const SizedBox(height: 24),
            _buildChecksList(),
            const SizedBox(height: 20),
            _buildRawHeadersCard(),
          ],
        ],
      ),
    );
  }

  Widget _buildScoreCard() {
    final color = _getScoreColor(_securityScore);
    final presentCount = _checks.where((c) => c['present'] == true).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.15),
            color.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Column(
        children: [
          Icon(_getScoreIcon(_securityScore), color: color, size: 44),
          const SizedBox(height: 12),
          Text(
            '$_securityScore',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: color,
              fontSize: 64,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '/ 100',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: color.withValues(alpha: 0.6),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Text(
              _getScoreLabel(_securityScore),
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '$presentCount of ${_checks.length} security headers present',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.9),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecksList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SECURITY HEADERS',
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.paleSlate,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        ..._checks.map((check) => _buildHeaderCheck(check)),
      ],
    );
  }

  Widget _buildHeaderCheck(Map<String, dynamic> check) {
    final present = check['present'] == true;
    final severity = check['severity'] as String;
    final severityColor = _getSeverityColor(severity);
    final statusColor = present ? Colors.greenAccent : Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(14),
        border:
        Border.all(color: statusColor.withValues(alpha: 0.25), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(13),
                topRight: Radius.circular(13),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  present ? Icons.check_circle : Icons.cancel,
                  color: statusColor,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    check['short'],
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: statusColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: severityColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: severityColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    severity,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: severityColor,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  present ? Icons.verified_user : Icons.warning_amber_rounded,
                  color: statusColor.withValues(alpha: 0.6),
                  size: 14,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  check['name'],
                  style: const TextStyle(
                    color: SecureSphereColors.paleSlate,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: SecureSphereColors.inkBlack.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: present
                      ? SelectableText(
                    check['value'],
                    style: const TextStyle(
                      color: SecureSphereColors.white,
                      fontSize: 11,
                      fontFamily: 'monospace',
                      height: 1.5,
                    ),
                  )
                      : Row(
                    children: [
                      Icon(
                        Icons.block,
                        color: statusColor.withValues(alpha: 0.6),
                        size: 12,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Header not present',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: statusColor.withValues(alpha: 0.7),
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  check['description'],
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRawHeadersCard() {
    return Container(
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _showRawHeaders = !_showRawHeaders),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(13),
              topRight: Radius.circular(13),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.list_alt,
                    color: SecureSphereColors.pacificBlue,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'ALL RESPONSE HEADERS',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: SecureSphereColors.pacificBlue
                          .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '${_headers.length}',
                      style: const TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.pacificBlue,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(
                      Icons.copy,
                      color: SecureSphereColors.paleSlate,
                      size: 16,
                    ),
                    onPressed: _copyAllHeaders,
                    tooltip: 'Copy all',
                  ),
                  Icon(
                    _showRawHeaders
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: SecureSphereColors.paleSlate,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_showRawHeaders)
            Container(
              decoration: BoxDecoration(
                color: SecureSphereColors.inkBlack.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(13),
                  bottomRight: Radius.circular(13),
                ),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _headers.entries.toList().asMap().entries.map((entry) {
                  final i = entry.key;
                  final h = entry.value;
                  final isSecurity = _checks.any(
                        (c) => c['name'].toString().toLowerCase() == h.key,
                  );
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 130,
                              child: Text(
                                h.key,
                                style: TextStyle(
                                  color: isSecurity
                                      ? SecureSphereColors.pacificBlue
                                      : SecureSphereColors.paleSlate
                                      .withValues(alpha: 0.8),
                                  fontSize: 10,
                                  fontFamily: 'monospace',
                                  fontWeight: isSecurity
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  height: 1.4,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SelectableText(
                                h.value,
                                style: const TextStyle(
                                  color: SecureSphereColors.white,
                                  fontSize: 10,
                                  fontFamily: 'monospace',
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i != _headers.length - 1)
                        Divider(
                          color: SecureSphereColors.paleSlate
                              .withValues(alpha: 0.05),
                          height: 1,
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}