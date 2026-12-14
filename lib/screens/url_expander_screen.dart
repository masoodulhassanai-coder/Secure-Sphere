import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/custom_colors.dart';
import '../services/url_jwt_service.dart';
import '../widgets/custom_alert.dart';

class UrlExpanderScreen extends StatefulWidget {
  const UrlExpanderScreen({super.key});

  @override
  State<UrlExpanderScreen> createState() => _UrlExpanderScreenState();
}

class _UrlExpanderScreenState extends State<UrlExpanderScreen> {
  final _urlController = TextEditingController();
  final _expanderService = UrlExpanderService();

  bool _isLoading = false;
  Map<String, dynamic>? _result;

  int _requestId = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _expand() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter a URL.", type: 'warning');
      return;
    }

    final runId = ++_requestId;
    setState(() {
      _isLoading = true;
      _result = null;
    });

    final result = await _expanderService.expandUrl(url);
    if (!mounted || _disposed || runId != _requestId) return;

    setState(() {
      _result = result;
      _isLoading = false;
    });

    if (result['success'] != true) {
      CustomAlert.show(context,
          message: result['error'] ?? "Failed to expand URL.", type: 'error');
    }
  }

  Future<void> _copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted || _disposed) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SecureSphereColors.prussianBlue,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: Colors.greenAccent.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.greenAccent, size: 22),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                "Copied to clipboard",
                style: TextStyle(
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

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Could not open URL.", type: 'error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'URL EXPANDER',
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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: SecureSphereColors.pacificBlue.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: SecureSphereColors.pacificBlue
                          .withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.link,
                      color: SecureSphereColors.pacificBlue,
                      size: 35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Reveal the Real Destination",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Shortened URLs like bit.ly and t.co hide where they really go. "
                        "Expand them safely before clicking.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'SHORT URL',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
                fontWeight: FontWeight.bold,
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
              decoration: InputDecoration(
                hintText: 'e.g., bit.ly/abc123',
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
                onPressed: _isLoading ? null : _expand,
                icon: const Icon(
                  Icons.open_in_new,
                  color: SecureSphereColors.inkBlack,
                ),
                label: Text(
                  _isLoading ? 'EXPANDING...' : 'EXPAND URL',
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 15,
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

            if (_result != null && _result!['success'] == true)
              _buildResult(_result!),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(Map<String, dynamic> result) {
    final original = result['original'] as String;
    final expanded = result['expanded'] as String;
    final title = result['title'] as String?;
    final chain = (result['chain'] as List).cast<Map<String, String>>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.greenAccent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.greenAccent.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: Colors.greenAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'FINAL DESTINATION',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.greenAccent,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(
                      Icons.copy,
                      color: Colors.greenAccent,
                      size: 18,
                    ),
                    onPressed: () => _copyToClipboard(expanded),
                    tooltip: 'Copy URL',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SelectableText(
                expanded,
                style: const TextStyle(
                  color: SecureSphereColors.white,
                  fontSize: 13,
                  fontFamily: 'monospace',
                  height: 1.4,
                ),
              ),
              if (title != null && title.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.title,
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.7),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate
                              .withValues(alpha: 0.8),
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () => _openUrl(expanded),
                  icon: const Icon(
                    Icons.launch,
                    color: SecureSphereColors.inkBlack,
                    size: 18,
                  ),
                  label: const Text(
                    'OPEN IN BROWSER',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontWeight: FontWeight.bold,
                      color: SecureSphereColors.inkBlack,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.greenAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        const Text(
          'REDIRECT CHAIN',
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.paleSlate,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            children: chain.asMap().entries.map((entry) {
              final i = entry.key;
              final hop = entry.value;
              final isLast = i == chain.length - 1;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SecureSphereColors.pacificBlue
                                .withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.pacificBlue,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(
                                hop['url']!,
                                style: const TextStyle(
                                  color: SecureSphereColors.white,
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                  height: 1.4,
                                ),
                              ),
                              Text(
                                isLast
                                    ? 'Final destination'
                                    : 'Redirects to next',
                                style: TextStyle(
                                  fontFamily: 'Orbitron',
                                  color: SecureSphereColors.paleSlate
                                      .withValues(alpha: 0.6),
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _statusColor(hop['status']!)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            hop['status']!,
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: _statusColor(hop['status']!),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    Divider(
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.05),
                      height: 1,
                      indent: 46,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'ORIGINAL: $original',
          style: TextStyle(
            color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
            fontSize: 11,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }

  Color _statusColor(String status) {
    final code = int.tryParse(status) ?? 0;
    if (code >= 200 && code < 300) return Colors.greenAccent;
    if (code >= 300 && code < 400) return Colors.amber;
    if (code >= 400) return Colors.redAccent;
    return SecureSphereColors.paleSlate;
  }
}