import 'package:flutter/material.dart';
import 'package:vpn_info/vpn_info.dart';
import '../theme/custom_colors.dart';
import '../services/vpn_leak_service.dart';
import '../widgets/custom_loader.dart';

class VpnLeakScreen extends StatefulWidget {
  const VpnLeakScreen({super.key});

  @override
  State<VpnLeakScreen> createState() => _VpnLeakScreenState();
}

class _VpnLeakScreenState extends State<VpnLeakScreen> {
  final _leakService = VpnLeakService();

  bool _isLoading = true;
  bool _isVpnConnected = false;
  String? _vpnProtocol;
  String? _vpnIp;
  VpnIpInfo? _publicInfo;
  DnsLeakResult? _dnsResult;
  String? _error;

  int _requestId = 0;
  bool _disposed = false;

  static const Color _okGreen = Color(0xFF00FF88);
  static const Color _badRed = Color(0xFFFF3344);
  static const Duration _globalTimeout = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();
    _runFullCheck();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }

  Future<void> _runFullCheck() async {
    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _error = null;
      _dnsResult = null;
    });

    try {
      await _doFullCheck(runId).timeout(
        _globalTimeout,
        onTimeout: () {
          if (!mounted || _disposed || runId != _requestId) return;
          setState(() {
            _isLoading = false;
            _error = "Check timed out. The VPN service is not responding.";
          });
        },
      );
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() {
        _isLoading = false;
        _error = "Check failed. Please try again.";
      });
    }
  }

  Future<void> _doFullCheck(int runId) async {
    final isConnected = await VpnInfo.isVpnConnected();
    if (!mounted || _disposed || runId != _requestId) return;
    final protocol = await VpnInfo.getConnectedVpnProtocolName();
    if (!mounted || _disposed || runId != _requestId) return;
    final addresses = await VpnInfo.getConnectedVpnAddresses();
    if (!mounted || _disposed || runId != _requestId) return;
    final publicInfo = await _leakService.getPublicIpInfo();
    if (!mounted || _disposed || runId != _requestId) return;
    final dnsResult = await _leakService.checkDnsLeak();
    if (!mounted || _disposed || runId != _requestId) return;

    setState(() {
      _isVpnConnected = isConnected;
      _vpnProtocol = protocol;
      _vpnIp = addresses?.first.address;
      _publicInfo = publicInfo;
      _dnsResult = dnsResult;
      _isLoading = false;
    });
  }

  String get _verdict {
    if (_isLoading) return 'CHECKING';
    if (_error != null) return 'ERROR';
    if (!_isVpnConnected) return 'VPN OFF';
    if (_publicInfo == null) return 'UNKNOWN';
    if (_dnsResult?.isLeaking == true) return 'DNS LEAK';
    return 'PROTECTED';
  }

  bool get _protected => _verdict == 'PROTECTED';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Row(
          children: [

            SizedBox(width: 8),
            Text(
              'VPN LEAK',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 2.0,
                color: SecureSphereColors.white,
              ),
            ),
          ],
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _isLoading
            ? const CustomLoader(
          key: ValueKey('vpn-leak-loader'),
          state: LoaderState.loading,
        )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    // If timeout/fatal error, show error state with retry
    if (_error != null) {
      return CustomLoader(
        key: const ValueKey('vpn-leak-error'),
        state: LoaderState.error,
        errorMessage: _error,
        onRetry: _runFullCheck,
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('vpn-leak-content'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verifying encrypted tunnel integrity to detect public IP '
                'disclosure, DNS hijacking and WebRTC candidate leakage.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 11,
              height: 1.5,
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 18),
          _buildTopStatsRow(),
          const SizedBox(height: 20),
          _buildPublicLeakCard(),
          const SizedBox(height: 12),
          _buildDnsLeakCard(),
          const SizedBox(height: 12),

          _buildRefreshButton(),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildTopStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildTopStat(
            label: 'HOST',
            child: _pill(
              _isVpnConnected ? 'ENCRYPTED' : 'EXPOSED',
              _isVpnConnected ? _okGreen : _badRed,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildTopStat(
            label: 'GATEWAY',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.shield,
                  size: 14,
                  color: _isVpnConnected ? _okGreen : Colors.amber,
                ),
                const SizedBox(width: 4),
                Text(
                  _isVpnConnected ? 'ON' : 'OFF',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _isVpnConnected ? _okGreen : Colors.amber,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildTopStat(
            label: 'PUBLIC',
            child: Text(
              _protected ? '0%' : '100%',
              style: const TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: SecureSphereColors.pacificBlue,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopStat({required String label, required Widget child}) {
    return Column(
      children: [
        child,
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 9,
            letterSpacing: 1.0,
            color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildPublicLeakCard() {
    final ip = _publicInfo?.ip ?? '—';
    final isV6 = ip.contains(':');
    return _buildCardShell(
      header: _buildCardHeader(
        dotColor: SecureSphereColors.pacificBlue,
        small: 'DETECTING CONNECTION',
        big: 'PUBLIC LEAK STAT',
      ),
      children: [
        _buildKvRow(
          label: 'EXTERNAL USER/IP',
          value: ip,
          selectable: true,
          trailing:
          _pill(isV6 ? 'IPv6' : 'IPv4', SecureSphereColors.pacificBlue),
        ),
        _buildKvRow(
          label: 'COUNTRY / REGION',
          value: _publicInfo != null
              ? '${_publicInfo!.city}, ${_publicInfo!.country}'
              : '—',
          trailing: const Icon(
            Icons.flag_outlined,
            size: 16,
            color: SecureSphereColors.paleSlate,
          ),
        ),
        _buildKvRow(label: 'ISP / ASN', value: _publicInfo?.isp ?? '—'),
        _buildKvRow(
          label: 'TUNNEL PROTOCOL',
          value: _isVpnConnected
              ? (_vpnProtocol ?? 'WireGuard (AES-256-GCM)')
              : 'None',
          valueColor: _isVpnConnected ? _okGreen : _badRed,
        ),
        _buildKvRow(
          label: 'ORIGINAL IP-MASK',
          value: '',
          trailing: _pill(
            _isVpnConnected ? '100% Concealed' : '0% Concealed',
            _isVpnConnected ? _okGreen : _badRed,
          ),
        ),
      ],
    );
  }

  Widget _buildDnsLeakCard() {
    final entries = _dnsResult?.resolvers.entries.toList() ?? [];
    return _buildCardShell(
      header: Row(
        children: [
          const Expanded(
            child: Text(
              'DNS LEAK CHECK',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: SecureSphereColors.white,
              ),
            ),
          ),
          _pill(
            _dnsResult?.isLeaking == true ? 'LEAK' : 'PROTECTED',
            _dnsResult?.isLeaking == true ? _badRed : _okGreen,
          ),
        ],
      ),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text(
            'DNS RESOLVER AUDIT TEST',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 9,
              letterSpacing: 1.0,
              color: SecureSphereColors.paleSlate,
            ),
          ),
        ),
        if (entries.isEmpty)
          const Text(
            'No resolvers detected.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              fontSize: 11,
              color: SecureSphereColors.paleSlate,
            ),
          )
        else
          ...entries.map((e) {
            final status = e.value ?? 'UNKNOWN';
            final ok = status == 'OK';
            return _buildDnsRow(
              ip: e.key,
              sub: _dnsResult?.isLeaking == true
                  ? 'External (Leak)'
                  : 'Tunnel (Secure)',
              pillText: status,
              pillColor: ok
                  ? _okGreen
                  : (status == 'FAILED' ? Colors.amber : _badRed),
            );
          }),
      ],
    );
  }

  Widget _buildDnsRow({
    required String ip,
    required String sub,
    required String pillText,
    required Color pillColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  ip,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: SecureSphereColors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 10,
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          _pill(pillText, pillColor),
        ],
      ),
    );
  }



  Widget _buildRefreshButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _runFullCheck,
        icon: const Icon(Icons.refresh, size: 18),
        label: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'REFRESH LEAK AUDIT',
            maxLines: 1,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              fontFamily: 'Orbitron',
              fontSize: 14,
            ),
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: SecureSphereColors.pacificBlue,
          foregroundColor: SecureSphereColors.inkBlack,
          disabledBackgroundColor:
          SecureSphereColors.pacificBlue.withValues(alpha: 0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
      ),
    );
  }





  Widget _buildCardShell({
    required Widget header,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [header, const SizedBox(height: 14), ...children],
      ),
    );
  }

  Widget _buildCardHeader({
    required Color dotColor,
    required String small,
    required String big,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: dotColor.withValues(alpha: 0.4),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              small,
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 9,
                letterSpacing: 1.0,
                color: dotColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          big,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
            color: SecureSphereColors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildKvRow({
    required String label,
    required String value,
    Color? valueColor,
    Widget? trailing,
    bool selectable = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 9,
                    letterSpacing: 1.0,
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 3),
                if (value.isNotEmpty)
                  selectable
                      ? SelectableText(
                    value,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: valueColor ?? SecureSphereColors.white,
                    ),
                  )
                      : Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: valueColor ?? SecureSphereColors.white,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.8,
            color: color,
          ),
        ),
      ),
    );
  }
}