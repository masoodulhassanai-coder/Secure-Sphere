import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../services/ip_service.dart';
import '../widgets/custom_alert.dart';

class PortScannerScreen extends StatefulWidget {
  const PortScannerScreen({super.key});

  @override
  State<PortScannerScreen> createState() => _PortScannerScreenState();
}

class _PortScannerScreenState extends State<PortScannerScreen> {
  final _scannerService = PortScannerService();
  final _hostController = TextEditingController();
  final _customPortsController = TextEditingController();

  bool _isScanning = false;
  bool _useCustomPorts = false;
  final Map<int, bool> _scanResults = {};
  int _scannedCount = 0;
  int _openCount = 0;
  int _totalPorts = 0;

  int _scanId = 0;
  bool _disposed = false;

  static const Duration _perPortTimeout = Duration(seconds: 3);

  @override
  void dispose() {
    _disposed = true;
    _scanId++;
    _hostController.dispose();
    _customPortsController.dispose();
    super.dispose();
  }

  void _cancelScan() {
    if (!_isScanning) return;
    setState(() {
      _isScanning = false;
    });
    // Bump scanId so the running loop exits on next guard check.
    _scanId++;
    _showIconSnack(
      icon: Icons.cancel_outlined,
      message: "Scan cancelled.",
      color: SecureSphereColors.amber,
    );
  }

  Future<void> _startScan() async {
    final host = _hostController.text.trim();
    if (host.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter a host or IP.", type: 'warning');
      return;
    }

    List<int> ports;
    if (_useCustomPorts) {
      final raw = _customPortsController.text.trim();
      if (raw.isEmpty) {
        CustomAlert.show(context,
            message: "Please enter at least one port.", type: 'warning');
        return;
      }
      ports = _scannerService.parsePorts(raw);
      if (ports.isEmpty) {
        CustomAlert.show(context,
            message: "Invalid ports. Use numbers 1-65535.", type: 'error');
        return;
      }
    } else {
      ports = PortScannerService.commonPorts.keys.toList();
    }

    final runId = ++_scanId;

    setState(() {
      _isScanning = true;
      _scanResults.clear();
      _scannedCount = 0;
      _openCount = 0;
      _totalPorts = ports.length;
    });

    final resolved = await _scannerService.resolveHost(host);
    if (!mounted || _disposed || runId != _scanId) return;

    if (resolved == null) {
      setState(() => _isScanning = false);
      CustomAlert.show(context,
          message: "Could not resolve host.", type: 'error');
      return;
    }

    for (final port in ports) {
      if (!mounted || _disposed || runId != _scanId) {
        return;
      }
      bool open = false;
      try {
        open = await _scannerService
            .checkPort(resolved, port, timeout: _perPortTimeout)
            .timeout(_perPortTimeout, onTimeout: () => false);
      } catch (_) {
        open = false;
      }
      if (!mounted || _disposed || runId != _scanId) return;

      setState(() {
        _scanResults[port] = open;
        _scannedCount++;
        if (open) _openCount++;
      });
    }

    if (!mounted || _disposed || runId != _scanId) return;

    setState(() => _isScanning = false);
    if (_openCount > 0) {
      _showIconSnack(
        icon: Icons.check_circle,
        message: "Scan complete: $_openCount open port(s).",
        color: Colors.greenAccent,
      );
    } else {
      _showIconSnack(
        icon: Icons.info_outline,
        message: "Scan complete: No open ports found.",
        color: SecureSphereColors.paleSlate,
      );
    }
  }

  void _showIconSnack({
    required IconData icon,
    required String message,
    required Color color,
  }) {
    if (!mounted || _disposed) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SecureSphereColors.prussianBlue,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.5),
        ),
        content: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 13,
                ),
              ),
            ),
          ],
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
          'PORT SCANNER',
          style: TextStyle(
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
            const Text(
              'Scan common or custom ports on any host or IP address.',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'HOST / IP',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _buildInput(
              controller: _hostController,
              hint: 'e.g., 8.8.8.8 or google.com',
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 16),

            Container(
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                ),
              ),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                title: const Text(
                  'Use Custom Ports',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  _useCustomPorts
                      ? 'Enter comma-separated ports'
                      : 'Scan ${PortScannerService.commonPorts.length} common ports',
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 11,
                  ),
                ),
                activeThumbColor: SecureSphereColors.inkBlack,
                activeTrackColor: SecureSphereColors.pacificBlue,
                value: _useCustomPorts,
                onChanged: _isScanning
                    ? null
                    : (v) => setState(() => _useCustomPorts = v),
              ),
            ),

            if (_useCustomPorts) ...[
              const SizedBox(height: 12),
              _buildInput(
                controller: _customPortsController,
                hint: 'e.g., 22, 80, 443, 8080',
                keyboardType: TextInputType.number,
              ),
            ],

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _isScanning ? null : _startScan,
                      icon: const Icon(
                        Icons.play_arrow,
                        color: SecureSphereColors.inkBlack,
                      ),
                      label: Text(
                        _isScanning ? 'SCANNING...' : 'START SCAN',
                        style: const TextStyle(
                          fontFamily: 'Orbitron',
                          fontSize: 16,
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
                ),
                if (_isScanning) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 50,
                    width: 100,
                    child: OutlinedButton(
                      onPressed: _cancelScan,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: SecureSphereColors.alertRed,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'CANCEL',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.alertRed,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            if (_totalPorts > 0) ...[
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isScanning
                        ? 'Scanning...'
                        : (_scannedCount < _totalPorts
                        ? 'Scan stopped'
                        : 'Scan complete'),
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '$_scannedCount / $_totalPorts',
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _totalPorts > 0 ? _scannedCount / _totalPorts : 0,
                  minHeight: 8,
                  backgroundColor:
                  SecureSphereColors.prussianBlue.withValues(alpha: 0.4),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    SecureSphereColors.pacificBlue,
                  ),
                ),
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  _chip(
                    Icons.check_circle,
                    '$_openCount Open',
                    Colors.greenAccent,
                  ),
                  const SizedBox(width: 8),
                  _chip(
                    Icons.block,
                    '${_scannedCount - _openCount} Closed',
                    Colors.redAccent,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              Container(
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  children: _scanResults.entries.map((entry) {
                    final port = entry.key;
                    final open = entry.value;
                    final service =
                        PortScannerService.commonPorts[port] ?? 'Custom';
                    return Column(
                      children: [
                        ListTile(
                          dense: true,
                          leading: Icon(
                            open ? Icons.lock_open : Icons.lock,
                            color: open
                                ? Colors.greenAccent
                                : Colors.redAccent,
                            size: 20,
                          ),
                          title: Text(
                            'Port $port',
                            style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            service,
                            style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.paleSlate,
                              fontSize: 11,
                            ),
                          ),
                          trailing: Text(
                            open ? 'OPEN' : 'CLOSED',
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: open
                                  ? Colors.greenAccent
                                  : Colors.redAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        if (entry.key != _scanResults.keys.last)
                          Divider(
                            color: SecureSphereColors.paleSlate
                                .withValues(alpha: 0.05),
                            height: 1,
                            indent: 60,
                          ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(
        fontFamily: 'Orbitron',
        color: SecureSphereColors.white,
      ),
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
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}