import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import '../theme/custom_colors.dart';
import '../widgets/custom_alert.dart';

class HashScreen extends StatefulWidget {
  const HashScreen({super.key});

  @override
  State<HashScreen> createState() => _HashScreenState();
}

class _HashScreenState extends State<HashScreen>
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
          'HASHER',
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
            Tab(text: 'GENERATOR', icon: Icon(Icons.tag, size: 18)),
            Tab(text: 'MATCHER', icon: Icon(Icons.fact_check, size: 18)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _GeneratorTab(),
          _MatcherTab(),
        ],
      ),
    );
  }
}

// ==========================================
// TAB 1: GENERATOR
// ==========================================
class _GeneratorTab extends StatefulWidget {
  const _GeneratorTab();

  @override
  State<_GeneratorTab> createState() => _GeneratorTabState();
}

class _GeneratorTabState extends State<_GeneratorTab>
    with AutomaticKeepAliveClientMixin {
  final _inputController = TextEditingController();
  Map<String, String> _hashes = {};

  Timer? _hashDebounce;
  bool _disposed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _disposed = true;
    _hashDebounce?.cancel();
    _inputController.dispose();
    super.dispose();
  }

  void _onInputChanged(String text) {
    _hashDebounce?.cancel();
    // Update char count instantly
    setState(() {});
    _hashDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted || _disposed) return;
      _generateHashes(text);
    });
  }

  void _generateHashes(String text) {
    if (text.isEmpty) {
      if (mounted) setState(() => _hashes = {});
      return;
    }
    final bytes = utf8.encode(text);
    if (!mounted) return;
    setState(() {
      _hashes = {
        'MD5': md5.convert(bytes).toString(),
        'SHA-1': sha1.convert(bytes).toString(),
        'SHA-224': sha224.convert(bytes).toString(),
        'SHA-256': sha256.convert(bytes).toString(),
        'SHA-384': sha384.convert(bytes).toString(),
        'SHA-512': sha512.convert(bytes).toString(),
      };
    });
  }

  void _clearInput() {
    _hashDebounce?.cancel();
    _inputController.clear();
    setState(() => _hashes = {});
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "$label hash copied!", type: 'success');
  }

  Color _getHashColor(String type) {
    switch (type) {
      case 'MD5':
      case 'SHA-1':
        return Colors.redAccent;
      case 'SHA-224':
        return Colors.amber;
      case 'SHA-256':
      case 'SHA-384':
      case 'SHA-512':
        return Colors.greenAccent;
      default:
        return Colors.white;
    }
  }

  String _getHashStatus(String type) {
    switch (type) {
      case 'MD5':
      case 'SHA-1':
        return 'WEAK';
      case 'SHA-224':
        return 'MODERATE';
      case 'SHA-256':
      case 'SHA-384':
      case 'SHA-512':
        return 'STRONG';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SecureSphereColors.pacificBlue.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.tag,
                    color: SecureSphereColors.pacificBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Type any text to instantly generate 6 cryptographic hashes.',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'INPUT TEXT',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                "${_inputController.text.length} chars",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _inputController,
            onChanged: _onInputChanged,
            maxLines: 5,
            style: const TextStyle(
              color: SecureSphereColors.white,
              fontSize: 14,
              fontFamily: 'monospace',
            ),
            decoration: InputDecoration(
              hintText: 'Type or paste text to hash...',
              hintStyle: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                fontSize: 13,
              ),
              filled: true,
              fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.all(16),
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
              suffixIcon: _inputController.text.isNotEmpty
                  ? Padding(
                padding: const EdgeInsets.only(bottom: 80),
                child: IconButton(
                  icon: const Icon(
                    Icons.clear,
                    color: SecureSphereColors.paleSlate,
                    size: 18,
                  ),
                  onPressed: _clearInput,
                ),
              )
                  : null,
            ),
          ),
          const SizedBox(height: 24),
          if (_hashes.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 30.0),
                child: Column(
                  children: [
                    Icon(
                      Icons.text_fields,
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.3),
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Start typing to see hashes...',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate
                            .withValues(alpha: 0.5),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _hashes.length,
              itemBuilder: (context, index) {
                final key = _hashes.keys.elementAt(index);
                final value = _hashes.values.elementAt(index);
                return _buildHashCard(
                  key,
                  value,
                  _getHashColor(key),
                  _getHashStatus(key),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildHashCard(
      String type,
      String hash,
      Color color,
      String status,
      ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 0),
            child: Row(
              children: [
                Text(
                  type,
                  style: TextStyle(
                    color: color,
                    fontFamily: 'Orbitron',
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: color,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.copy, color: color, size: 18),
                  onPressed: () => _copyToClipboard(hash, type),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
            child: SelectableText(
              hash,
              style: const TextStyle(
                color: SecureSphereColors.white,
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// TAB 2: MATCHER
// ==========================================
class _MatcherTab extends StatefulWidget {
  const _MatcherTab();

  @override
  State<_MatcherTab> createState() => _MatcherTabState();
}

class _MatcherTabState extends State<_MatcherTab>
    with AutomaticKeepAliveClientMixin {
  final _hashController = TextEditingController();
  final _plainController = TextEditingController();

  String _selectedAlgorithm = 'SHA-256';
  bool? _matchResult;
  String _computedHash = '';

  static const List<String> _algorithms = [
    'MD5',
    'SHA-1',
    'SHA-224',
    'SHA-256',
    'SHA-384',
    'SHA-512',
  ];

  @override
  bool get wantKeepAlive => true;

  void _computeHash() {
    final plain = _plainController.text;
    if (plain.isEmpty) {
      setState(() {
        _computedHash = '';
        _matchResult = null;
      });
      return;
    }
    final bytes = utf8.encode(plain);
    String computed = '';
    switch (_selectedAlgorithm) {
      case 'MD5':
        computed = md5.convert(bytes).toString();
        break;
      case 'SHA-1':
        computed = sha1.convert(bytes).toString();
        break;
      case 'SHA-224':
        computed = sha224.convert(bytes).toString();
        break;
      case 'SHA-256':
        computed = sha256.convert(bytes).toString();
        break;
      case 'SHA-384':
        computed = sha384.convert(bytes).toString();
        break;
      case 'SHA-512':
        computed = sha512.convert(bytes).toString();
        break;
    }
    setState(() => _computedHash = computed);
  }

  void _checkMatch() {
    if (_hashController.text.trim().isEmpty ||
        _plainController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Enter both the known hash and the original text.",
          type: 'warning');
      return;
    }
    _computeHash();
    setState(
          () => _matchResult =
          _hashController.text.trim().toLowerCase() ==
              _computedHash.toLowerCase(),
    );
  }

  void _reset() {
    setState(() {
      _hashController.clear();
      _plainController.clear();
      _computedHash = '';
      _matchResult = null;
    });
  }

  @override
  void dispose() {
    _hashController.dispose();
    _plainController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SecureSphereColors.pacificBlue.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.fact_check,
                    color: SecureSphereColors.pacificBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Verify if a known hash matches the original text.',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'ALGORITHM',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedAlgorithm,
                isExpanded: true,
                dropdownColor: SecureSphereColors.prussianBlue,
                icon: const Icon(
                  Icons.arrow_drop_down,
                  color: SecureSphereColors.paleSlate,
                ),
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 14,
                ),
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _selectedAlgorithm = v;
                      _matchResult = null;
                      _computeHash();
                    });
                  }
                },
                items: _algorithms
                    .map(
                      (a) => DropdownMenuItem<String>(
                    value: a,
                    child: Text(
                      a,
                      style: const TextStyle(fontFamily: 'Orbitron'),
                    ),
                  ),
                )
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'KNOWN HASH',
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
            controller: _hashController,
            maxLines: 3,
            style: const TextStyle(
              color: SecureSphereColors.white,
              fontSize: 13,
              fontFamily: 'monospace',
            ),
            decoration: InputDecoration(
              hintText: 'Paste the hash to verify...',
              hintStyle: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                fontSize: 13,
              ),
              filled: true,
              fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.all(14),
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
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'ORIGINAL TEXT',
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
            controller: _plainController,
            maxLines: 3,
            onChanged: (_) => _computeHash(),
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontSize: 14,
            ),
            decoration: InputDecoration(
              hintText: 'Enter the original text...',
              hintStyle: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                fontSize: 13,
              ),
              filled: true,
              fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.all(14),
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
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _reset,
                  icon: const Icon(
                    Icons.clear,
                    color: SecureSphereColors.paleSlate,
                    size: 18,
                  ),
                  label: const Text(
                    'RESET',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(
                      color: SecureSphereColors.paleSlate,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _checkMatch,
                  icon: const Icon(
                    Icons.fact_check,
                    color: SecureSphereColors.inkBlack,
                  ),
                  label: const Text(
                    'CHECK MATCH',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.inkBlack,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: SecureSphereColors.pacificBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_matchResult != null) _buildResult(),
        ],
      ),
    );
  }

  Widget _buildResult() {
    final isMatch = _matchResult == true;
    final color = isMatch ? Colors.greenAccent : Colors.redAccent;
    final icon = isMatch ? Icons.check_circle : Icons.cancel;
    final title = isMatch ? 'MATCH FOUND' : 'NO MATCH';
    final message = isMatch
        ? 'The original text produces exactly this hash.'
        : 'The original text does NOT produce this hash.';

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.4), width: 1.5),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 48),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontFamily: 'Orbitron',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: color.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'COMPUTED $_selectedAlgorithm HASH',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText(
                _computedHash,
                style: const TextStyle(
                  color: SecureSphereColors.white,
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}