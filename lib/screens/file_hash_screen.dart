import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'package:crypto/crypto.dart';
import '../theme/custom_colors.dart';
import '../services/virustotal_service.dart';
import '../widgets/custom_alert.dart';

class FileHashScreen extends StatefulWidget {
  const FileHashScreen({super.key});

  @override
  State<FileHashScreen> createState() => _FileHashScreenState();
}

class _FileHashScreenState extends State<FileHashScreen> {
  String? _fileName;
  String? _fileSize;
  String? _sha256Hash;
  bool _isHashing = false;

  bool _isCheckingVT = false;
  Map<String, dynamic>? _vtResult;
  final _vtService = VirusTotalService();

  int _pickId = 0;
  int _vtId = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _pickId++;
    _vtId++;
    super.dispose();
  }

  Future<void> _pickFile() async {
    final runId = ++_pickId;

    try {
      final XFile? pickedFile = await openFile();
      if (pickedFile == null) return;
      if (!mounted || _disposed || runId != _pickId) return;

      File file = File(pickedFile.path);

      setState(() {
        _fileName = pickedFile.name;
        _fileSize = "${(file.lengthSync() / 1024).toStringAsFixed(2)} KB";
        _isHashing = true;
        _sha256Hash = null;
        _vtResult = null;
      });

      final bytes = await file.readAsBytes();
      if (!mounted || _disposed || runId != _pickId) return;

      final hash = sha256.convert(bytes).toString();

      setState(() {
        _sha256Hash = hash;
        _isHashing = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _pickId) return;
      setState(() => _isHashing = false);
      CustomAlert.show(context, message: "Error reading file.", type: 'error');
    }
  }

  Future<void> _checkVirusTotal() async {
    if (_sha256Hash == null) return;

    final runId = ++_vtId;

    setState(() {
      _isCheckingVT = true;
      _vtResult = null;
    });

    final result = await _vtService.checkHash(_sha256Hash!);

    if (!mounted || _disposed || runId != _vtId) return;
    setState(() {
      _vtResult = result;
      _isCheckingVT = false;
    });
  }

  void _copyToClipboard() {
    if (_sha256Hash == null) return;
    Clipboard.setData(ClipboardData(text: _sha256Hash!));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "SHA-256 Copied!", type: 'success');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'FILE INTEGRITY',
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
              'Select any file to generate its SHA-256 hash and verify its integrity.',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isHashing ? null : _pickFile,
                icon: const Icon(
                  Icons.folder_open,
                  color: SecureSphereColors.inkBlack,
                ),
                label: const Text(
                  'SELECT FILE',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.inkBlack,
                    fontWeight: FontWeight.bold,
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

            const SizedBox(height: 32),

            if (_fileName != null) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('FILE NAME', _fileName!),
                    const SizedBox(height: 12),
                    _buildInfoRow('FILE SIZE', _fileSize!),
                    const Divider(
                      color: SecureSphereColors.paleSlate,
                      height: 32,
                    ),

                    if (_isHashing)
                    // Text-only loading state — no inline spinner.
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.hourglass_top,
                              color: SecureSphereColors.pacificBlue,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Generating SHA-256 hash…',
                              style: TextStyle(
                                fontFamily: 'Orbitron',
                                color: SecureSphereColors.paleSlate,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_sha256Hash != null) ...[
                      const Text(
                        'SHA-256 HASH',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.laserGreen,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: SecureSphereColors.inkBlack,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: SecureSphereColors.laserGreen
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                _sha256Hash!,
                                style: const TextStyle(
                                  color: SecureSphereColors.laserGreen,
                                  fontFamily: 'monospace',
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.copy,
                                color: SecureSphereColors.paleSlate,
                              ),
                              onPressed: _copyToClipboard,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: _isCheckingVT ? null : _checkVirusTotal,
                          icon: const Icon(Icons.shield, color: Colors.white),
                          label: Text(
                            _isCheckingVT ? 'SCANNING...' : 'SCAN',
                            style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      if (_vtResult != null) ...[
                        const SizedBox(height: 20),
                        _buildVtResultCard(),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVtResultCard() {
    final String status = _vtResult!['status'] as String? ?? 'error';
    final String title = _vtResult!['title'] as String? ?? 'UNKNOWN ERROR';
    final String message =
        _vtResult!['message'] as String? ?? 'Something went wrong.';
    final String details =
        _vtResult!['details'] as String? ?? 'Please try again.';

    Color color;
    IconData icon;

    if (status == 'safe') {
      color = SecureSphereColors.laserGreen;
      icon = Icons.verified_user;
    } else if (status == 'malicious') {
      color = SecureSphereColors.alertRed;
      icon = Icons.gpp_bad;
    } else if (status == 'unknown') {
      color = SecureSphereColors.amber;
      icon = Icons.help_outline;
    } else {
      color = SecureSphereColors.alertRed;
      icon = Icons.error_outline;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 48),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 18,
              fontFamily: 'Orbitron',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            details,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}