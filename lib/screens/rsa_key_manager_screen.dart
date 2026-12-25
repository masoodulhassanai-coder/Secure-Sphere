import 'dart:isolate';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/custom_colors.dart';
import '../services/rsa_key_storage.dart';
import '../services/contacts_storage.dart';
import '../services/crypto_state_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class RsaKeyManagerScreen extends StatefulWidget {
  final bool embedded;
  const RsaKeyManagerScreen({super.key, this.embedded = false});

  @override
  State<RsaKeyManagerScreen> createState() => _RsaKeyManagerScreenState();
}

class _RsaKeyManagerScreenState extends State<RsaKeyManagerScreen> {
  final _storage = RsaKeyStorage();
  final _contactsStorage = ContactsStorage();

  bool _isLoading = true;
  bool _isGenerating = false; // Controls the full-screen overlay
  String? _loadError;
  List<RsaKeyPair> _pairs = [];
  RsaKeyPair? _selectedPair;

  int _loadId = 0;
  int _genId = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    _genId++;
    super.dispose();
  }

  Future<void> _load() async {
    final runId = ++_loadId;
    try {
      final pairs = await _storage.getAll();
      if (!mounted || _disposed || runId != _loadId) return;

      setState(() {
        _pairs = pairs;
        _isLoading = false;
        _loadError = null;
        if (_selectedPair != null && !pairs.any((p) => p.id == _selectedPair!.id)) {
          _selectedPair = null;
        }
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _generateNew() async {
    final nameController = TextEditingController();
    String saveOption = 'my_keys';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: SecureSphereColors.prussianBlue,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          title: const Text(
            'Generate Key Pair',
            style: TextStyle(color: Colors.white, fontFamily: 'Orbitron', fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'e.g., "Friend", "Work"',
                    hintStyle: const TextStyle(fontFamily: 'Orbitron', color: Colors.white54),
                    filled: true,
                    fillColor: SecureSphereColors.inkBlack,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'SAVE TO CONTACTS AS:',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 8),
                _buildRadioOption('my_keys', 'Do not save to Contacts', saveOption, (v) => setDialogState(() => saveOption = v)),
                _buildRadioOption('public', 'Public Key Only', saveOption, (v) => setDialogState(() => saveOption = v)),
                _buildRadioOption('private', 'Private Key Only', saveOption, (v) => setDialogState(() => saveOption = v)),
                _buildRadioOption('both', 'Both (2 separate contacts)', saveOption, (v) => setDialogState(() => saveOption = v)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('CANCEL', style: TextStyle(fontFamily: 'Orbitron', color: Colors.white54)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('GENERATE', style: TextStyle(fontFamily: 'Orbitron', color: SecureSphereColors.pacificBlue)),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    final name = nameController.text.trim();
    if (name.isEmpty) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context, message: "Name cannot be empty.", type: 'warning');
      return;
    }
    if (!mounted || _disposed) return;

    final runId = ++_genId;
    // 👇 This triggers the full screen overlay
    setState(() => _isGenerating = true);

    try {
      // Generate RSA keys in a background isolate
      final generatedKeys = await Isolate.run(generateRsaKeyPairIsolate);

      final newPair = RsaKeyPair(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        publicKey: generatedKeys['public']!,
        privateKey: generatedKeys['private']!,
        createdAt: DateTime.now(),
      );

      final allPairs = await _storage.getAll();
      allPairs.add(newPair);
      await _storage.saveAll(allPairs);

      if (saveOption == 'public') {
        await _contactsStorage.addContact(name: name, key: newPair.publicKey, keyType: 'public');
      } else if (saveOption == 'private') {
        await _contactsStorage.addContact(name: name, key: newPair.privateKey, keyType: 'private');
      } else if (saveOption == 'both') {
        await _contactsStorage.addContact(name: name, key: newPair.publicKey, keyType: 'public');
        await _contactsStorage.addContact(name: name, key: newPair.privateKey, keyType: 'private');
      }

      if (!mounted || _disposed || runId != _genId) return;

      await _load();
      if (!mounted || _disposed || runId != _genId) return;

      // 👇 Hide overlay
      setState(() => _isGenerating = false);

      String successMsg = "Key pair '$name' generated!";
      if (saveOption == 'public' || saveOption == 'both') successMsg += "\nSaved Public Key to Contacts.";
      if (saveOption == 'private' || saveOption == 'both') successMsg += "\nSaved Private Key to Contacts.";

      CustomAlert.show(context, message: successMsg, type: 'success');
    } catch (e) {
      if (!mounted || _disposed || runId != _genId) return;
      // 👇 Hide overlay on error
      setState(() => _isGenerating = false);
      CustomAlert.show(context, message: "Error: $e", type: 'error');
    }
  }

  Widget _buildRadioOption(String value, String label, String groupValue, ValueChanged<String> onChanged) {
    return InkWell(
      onTap: () => onChanged(value),
      child: Row(
        children: [
          Radio<String>(
            value: value,
            groupValue: groupValue,
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
            activeColor: SecureSphereColors.pacificBlue,
          ),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deletePair(RsaKeyPair pair) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SecureSphereColors.prussianBlue,
        title: Text(
          'Delete "${pair.name}"?',
          style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white, fontSize: 16),
        ),
        content: const Text(
          'This cannot be undone.',
          style: TextStyle(fontFamily: 'Orbitron', color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL', style: TextStyle(fontFamily: 'Orbitron', color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('DELETE', style: TextStyle(fontFamily: 'Orbitron', color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    if (!mounted || _disposed) return;

    await _storage.deletePair(pair.id);
    if (!mounted || _disposed) return;
    if (_selectedPair?.id == pair.id) {
      _selectedPair = null;
    }
    await _load();
  }

  String _stripPemHeaders(String pem) {
    return pem
        .replaceAll(RegExp(r'-----BEGIN [A-Z ]+-----'), '')
        .replaceAll(RegExp(r'-----END [A-Z ]+-----'), '')
        .replaceAll(RegExp(r'\s'), '')
        .trim();
  }

  Future<void> _copy(String pemValue, String label) async {
    final rawKey = _stripPemHeaders(pemValue);
    await Clipboard.setData(ClipboardData(text: rawKey));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "$label copied (raw base64)!", type: 'success');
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
      return const CustomLoader(key: ValueKey('rsa-keys-loader'), state: LoaderState.loading);
    }

    if (_loadError != null) {
      return CustomLoader(
        key: const ValueKey('rsa-keys-error'),
        state: LoaderState.error,
        errorMessage: _loadError,
        onRetry: () {
          setState(() {
            _isLoading = true;
            _loadError = null;
          });
          _load();
        },
      );
    }

    return _buildContent();
  }

  Widget _buildContent() {
    // 👇 Wrapped in a Stack so the overlay can float on top
    final content = Stack(
      children: [
        SingleChildScrollView(
          key: const ValueKey('rsa-keys-content'),
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isGenerating ? null : _generateNew,
                  icon: const Icon(Icons.add_circle_outline, color: Colors.black),
                  label: const Text(
                    'GENERATE NEW KEY PAIR',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.black,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SecureSphereColors.pacificBlue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              if (_pairs.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: Text(
                      'No key pairs yet.',
                      style: TextStyle(fontFamily: 'Orbitron', color: SecureSphereColors.paleSlate, fontSize: 13),
                    ),
                  ),
                )
              else ...[
                Text(
                  'SAVED KEY PAIRS (${_pairs.length})',
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 10),
                ..._pairs.map(_buildPairTile),

                if (_selectedPair != null) ...[
                  const SizedBox(height: 20),
                  _buildSelectedPairDetails(_selectedPair!),
                ],
              ],
            ],
          ),
        ),

        // 👇 THE NEW FULL-SCREEN LOADING OVERLAY
        if (_isGenerating)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.75),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(
                      color: SecureSphereColors.pacificBlue,
                      strokeWidth: 3,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Generating 2048-bit RSA Keys...',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This uses math to create secure keys.\nIt may take a few seconds.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.white54,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    if (widget.embedded) return content;

    return Scaffold(
      key: const ValueKey('rsa-keys-scaffold'),
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'RSA KEY MANAGER',
          style: TextStyle(fontFamily: 'Orbitron', fontSize: 16, color: SecureSphereColors.white),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: content,
    );
  }

  Widget _buildPairTile(RsaKeyPair pair) {
    final isSelected = _selectedPair?.id == pair.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isSelected ? SecureSphereColors.pacificBlue.withValues(alpha: 0.1) : SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? SecureSphereColors.pacificBlue : SecureSphereColors.paleSlate.withValues(alpha: 0.1),
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onTap: () {
            setState(() {
              _selectedPair = isSelected ? null : pair;
            });
          },
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: SecureSphereColors.pacificBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.key, color: SecureSphereColors.pacificBlue, size: 20),
          ),
          title: Text(
            pair.name,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.delete, color: SecureSphereColors.alertRed, size: 18),
                onPressed: () => _deletePair(pair),
                tooltip: 'Delete',
              ),
              Icon(
                isSelected ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                color: SecureSphereColors.paleSlate,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedPairDetails(RsaKeyPair pair) {
    return Container(
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SecureSphereColors.pacificBlue),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRawKeyBlock('PUBLIC KEY', pair.publicKey, SecureSphereColors.pacificBlue, Icons.public),
          Divider(color: SecureSphereColors.paleSlate.withValues(alpha: 0.1), height: 1),
          _buildRawKeyBlock('PRIVATE KEY', pair.privateKey, Colors.redAccent, Icons.lock),
        ],
      ),
    );
  }

  Widget _buildRawKeyBlock(String title, String pemValue, Color color, IconData icon) {
    final rawKey = _stripPemHeaders(pemValue);

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: Icon(Icons.copy, color: color, size: 16),
                onPressed: () => _copy(pemValue, title),
                tooltip: 'Copy raw key',
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            constraints: const BoxConstraints(maxHeight: 100),
            decoration: BoxDecoration(
              color: SecureSphereColors.inkBlack.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                rawKey,
                style: const TextStyle(color: Colors.white, fontSize: 9, fontFamily: 'monospace', height: 1.4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}