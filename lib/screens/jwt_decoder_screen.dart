import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/custom_colors.dart';
import '../services/url_jwt_service.dart';
import '../widgets/custom_alert.dart';

class JwtDecoderScreen extends StatefulWidget {
  const JwtDecoderScreen({super.key});

  @override
  State<JwtDecoderScreen> createState() => _JwtDecoderScreenState();
}

class _JwtDecoderScreenState extends State<JwtDecoderScreen> {
  final _tokenController = TextEditingController();
  final _decoderService = JwtDecoderService();

  Map<String, dynamic>? _result;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _decode() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _result = null);
      CustomAlert.show(context,
          message: "Please paste a JWT token.", type: 'warning');
      return;
    }

    final result = _decoderService.decodeJwt(token);
    if (!mounted || _disposed) return;

    setState(() => _result = result);

    if (result['success'] != true) {
      CustomAlert.show(context,
          message: result['error'] ?? "Invalid JWT.", type: 'error');
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    if (!mounted || _disposed) return;
    if (data?.text != null && data!.text!.isNotEmpty) {
      setState(() {
        _tokenController.text = data.text!;
        _result = null; // clear stale result
      });
    }
  }

  void _clearInput() {
    setState(() {
      _tokenController.clear();
      _result = null;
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
          'JWT DECODER',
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
                      Icons.code,
                      color: SecureSphereColors.pacificBlue,
                      size: 35,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Inspect JWT Tokens",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Decode JSON Web Tokens to inspect headers, payload, and claims. "
                        "Your token is never sent to a server.",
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

            // Label row with PASTE button (no listener needed)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'JWT TOKEN',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(
                    Icons.paste,
                    color: SecureSphereColors.pacificBlue,
                    size: 16,
                  ),
                  label: const Text(
                    'PASTE',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // TextField without suffix icon hack — uses ValueListenableBuilder
            Stack(
              children: [
                TextField(
                  controller: _tokenController,
                  maxLines: 5,
                  minLines: 5,
                  style: const TextStyle(
                    color: SecureSphereColors.white,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                  decoration: InputDecoration(
                    hintText: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
                    hintStyle: TextStyle(
                      fontFamily: 'monospace',
                      color:
                      SecureSphereColors.paleSlate.withValues(alpha: 0.5),
                      fontSize: 12,
                    ),
                    filled: true,
                    fillColor:
                    SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                    contentPadding: const EdgeInsets.fromLTRB(14, 14, 40, 14),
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
                // Clear button positioned top-right, always visible when there's text
                Positioned(
                  top: 4,
                  right: 4,
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _tokenController,
                    builder: (context, value, _) {
                      if (value.text.isEmpty) return const SizedBox.shrink();
                      return IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: SecureSphereColors.paleSlate,
                          size: 18,
                        ),
                        onPressed: _clearInput,
                        tooltip: 'Clear',
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _decode,
                icon: const Icon(
                  Icons.code,
                  color: SecureSphereColors.inkBlack,
                ),
                label: const Text(
                  'DECODE',
                  style: TextStyle(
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
    final rawHeader = result['header'];
    final rawPayload = result['payload'];
    if (rawHeader is! Map || rawPayload is! Map) {
      return const SizedBox.shrink();
    }

    final header = Map<String, dynamic>.from(rawHeader);
    final payload = Map<String, dynamic>.from(rawPayload);
    final claims = _decoderService.extractClaims(payload);

    bool isExpired = false;
    if (payload.containsKey('exp') && payload['exp'] is int) {
      final expTime =
      DateTime.fromMillisecondsSinceEpoch(payload['exp'] * 1000);
      isExpired = expTime.isBefore(DateTime.now());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isExpired)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.redAccent.withValues(alpha: 0.3),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.redAccent,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "This token is EXPIRED. Do not use it for authentication.",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.redAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

        if (claims.isNotEmpty) ...[
          _buildSectionHeader('CLAIMS', Icons.info_outline),
          Container(
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              children: claims.entries.toList().asMap().entries.map((mapEntry) {
                final i = mapEntry.key;
                final claim = mapEntry.value;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 100,
                            child: Text(
                              claim.key,
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: SecureSphereColors.paleSlate,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SelectableText(
                              claim.value,
                              style: const TextStyle(
                                color: SecureSphereColors.white,
                                fontSize: 12,
                                fontFamily: 'monospace',
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i != claims.length - 1)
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
          const SizedBox(height: 20),
        ],

        _buildSectionHeader('HEADER', Icons.data_object),
        _buildJsonCard(header, SecureSphereColors.pacificBlue),
        const SizedBox(height: 20),

        _buildSectionHeader('PAYLOAD', Icons.data_object),
        _buildJsonCard(payload, Colors.amber),
        const SizedBox(height: 20),

        _buildSectionHeader('SIGNATURE', Icons.lock),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 8),
            iconColor: SecureSphereColors.paleSlate,
            collapsedIconColor: SecureSphereColors.paleSlate,
            title: const Text(
              'Why is this not verified?',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue
                      .withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                    SecureSphereColors.paleSlate.withValues(alpha: 0.08),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.lock_outline,
                          color: SecureSphereColors.pacificBlue,
                          size: 16,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Signature Verification',
                          style: TextStyle(
                            fontFamily: 'Orbitron',
                            color: SecureSphereColors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The JWT is signed to prove the token was issued by a trusted server. '
                          'To verify the signature, the secret key must be known — and that key only exists on the server that issued the token.',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate
                            .withValues(alpha: 0.9),
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Icon(
                            Icons.info_outline,
                            color: Colors.amber,
                            size: 14,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'This tool decodes the token so you can inspect its contents. It does NOT verify the signature. Treat any token you paste here as untrusted.',
                              style: TextStyle(
                                fontFamily: 'Orbitron',
                                color: Colors.amber,
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: SecureSphereColors.pacificBlue, size: 16),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.pacificBlue,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJsonCard(Map<String, dynamic> data, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: data.entries.map((entry) {
          String value;
          try {
            if (entry.value is Map || entry.value is List) {
              value = const JsonEncoder.withIndent('  ').convert(entry.value);
            } else {
              value = entry.value?.toString() ?? 'null';
            }
          } catch (_) {
            value = entry.value?.toString() ?? 'null';
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${entry.key}": ',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontFamily: 'monospace',
                    height: 1.4,
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    value,
                    style: const TextStyle(
                      color: SecureSphereColors.white,
                      fontSize: 12,
                      fontFamily: 'monospace',
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}