import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'; // Required for compute()
import '../theme/custom_colors.dart';
import '../services/crypto_state_service.dart';
import '../services/rsa_key_storage.dart';
import '../services/contacts_storage.dart';
import '../widgets/custom_alert.dart';

class TextEncryptionScreen extends StatefulWidget {
  final bool embedded;
  const TextEncryptionScreen({super.key, this.embedded = false});

  @override
  State<TextEncryptionScreen> createState() => _TextEncryptionScreenState();
}

class _TextEncryptionScreenState extends State<TextEncryptionScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final TabController _tabController;
  final _rsaStorage = RsaKeyStorage();
  final _contactsStorage = ContactsStorage();

  final _plainController = TextEditingController();
  final _encKeyController = TextEditingController();
  bool _isEncrypting = false;
  String? _encryptedResult;
  bool _obscureEncKey = true;
  String _encryptMode = 'AES';

  final _cipherController = TextEditingController();
  final _decKeyController = TextEditingController();
  bool _isDecrypting = false;
  String? _decryptedResult;
  bool _obscureDecKey = true;
  String _decryptMode = 'AES';

  List<Contact> _publicContacts = [];
  List<Contact> _privateContacts = [];
  List<RsaKeyPair> _myKeys = [];
  String? _selectedEncryptContactId;
  String? _selectedDecryptKeyId;

  int _encryptId = 0;
  int _decryptId = 0;
  int _refreshId = 0;
  bool _disposed = false;

  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);
  bool _wasVisible = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _refreshDropdowns();
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (!mounted || _disposed) return;
    if (_tabController.indexIsChanging) return;
    _refreshDropdowns();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.of(context);
    if (!_wasVisible && isVisible) {
      final since = DateTime.now().difference(_lastRefresh);
      if (since.inSeconds >= 2) _refreshDropdowns();
    }
    _wasVisible = isVisible;
  }

  Future<void> _refreshDropdowns() async {
    final runId = ++_refreshId;
    try {
      final publicKeys = await _contactsStorage.getPublicKeys();
      final privateKeys = await _contactsStorage.getPrivateKeys();
      final myKeys = await _rsaStorage.getAll();
      if (!mounted || _disposed || runId != _refreshId) return;

      _lastRefresh = DateTime.now();
      setState(() {
        _publicContacts = publicKeys;
        _privateContacts = privateKeys;
        _myKeys = myKeys;

        if (_selectedEncryptContactId != null &&
            _selectedEncryptContactId != '__manual__' &&
            !_publicContacts.any((c) => c.id == _selectedEncryptContactId)) {
          _selectedEncryptContactId = null;
          _encKeyController.clear();
        }
        if (_selectedDecryptKeyId != null &&
            _selectedDecryptKeyId != '__manual__') {
          final id = _selectedDecryptKeyId!.startsWith('mykey_')
              ? _selectedDecryptKeyId!.replaceFirst('mykey_', '')
              : _selectedDecryptKeyId!.startsWith('contact_')
              ? _selectedDecryptKeyId!.replaceFirst('contact_', '')
              : null;
          final stillExists = id != null &&
              (_myKeys.any((k) => k.id == id) ||
                  _privateContacts.any((c) => c.id == id));
          if (!stillExists) {
            _selectedDecryptKeyId = null;
            _decKeyController.clear();
          }
        }
      });
    } catch (e) {
      debugPrint("Refresh error: $e");
    }
  }

  String _cleanKey(String key) {
    return key
        .replaceAll(RegExp(r'-----BEGIN [A-Z ]+-----'), '')
        .replaceAll(RegExp(r'-----END [A-Z ]+-----'), '')
        .replaceAll(RegExp(r'\s'), '')
        .trim();
  }

  @override
  void dispose() {
    _disposed = true;
    _encryptId++;
    _decryptId++;
    _refreshId++;
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _plainController.dispose();
    _encKeyController.dispose();
    _cipherController.dispose();
    _decKeyController.dispose();
    super.dispose();
  }

  Future<void> _encrypt() async {
    if (_plainController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter text to encrypt.", type: 'warning');
      return;
    }
    if (_encKeyController.text.isEmpty) {
      CustomAlert.show(
        context,
        message: _encryptMode == 'AES'
            ? "Please enter a password."
            : "Please select or paste a public key.",
        type: 'warning',
      );
      return;
    }
    if (_encryptMode == 'AES' && _encKeyController.text.length < 8) {
      CustomAlert.show(context,
          message: "Password must be at least 8 characters.",
          type: 'warning');
      return;
    }
    if (_encryptMode != 'AES') {
      final compact = _encKeyController.text.replaceAll(RegExp(r'\s'), '');
      if (compact.length < 100) {
        CustomAlert.show(context,
            message: "That key looks too short to be a valid RSA public key.",
            type: 'warning');
        return;
      }
    }

    final plain = _plainController.text;
    final key = _encKeyController.text;
    final mode = _encryptMode;

    final runId = ++_encryptId;
    setState(() {
      _isEncrypting = true;
      _encryptedResult = null;
    });

    try {
      String result;
      switch (mode) {
        case 'AES':
          result = await compute(_encryptAesTask, [plain, key]);
          break;
        case 'RSA':
          result = await compute(_encryptRsaTask, [plain, key]);
          break;
        case 'HYBRID':
          result = await compute(_encryptHybridTask, [plain, key]);
          break;
        default:
          throw Exception("Unknown mode.");
      }
      if (!mounted || _disposed || runId != _encryptId) return;
      setState(() {
        _encryptedResult = result;
        _isEncrypting = false;
      });
      CustomAlert.show(context,
          message: "Text encrypted successfully!", type: 'success');
    } catch (e) {
      if (!mounted || _disposed || runId != _encryptId) return;
      setState(() => _isEncrypting = false);
      CustomAlert.show(context,
          message: "Encryption failed: $e", type: 'error');
    }
  }

  Future<void> _decrypt() async {
    if (_cipherController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Please paste the encrypted text.", type: 'warning');
      return;
    }
    if (_decKeyController.text.isEmpty) {
      CustomAlert.show(
        context,
        message: _decryptMode == 'AES'
            ? "Please enter the password."
            : "Please select or paste your private key.",
        type: 'warning',
      );
      return;
    }
    if (_decryptMode != 'AES') {
      final compact = _decKeyController.text.replaceAll(RegExp(r'\s'), '');
      if (compact.length < 100) {
        CustomAlert.show(context,
            message: "That key looks too short to be a valid RSA private key.",
            type: 'warning');
        return;
      }
    }

    final cipher = _cipherController.text;
    final key = _decKeyController.text;
    final mode = _decryptMode;

    final runId = ++_decryptId;
    setState(() {
      _isDecrypting = true;
      _decryptedResult = null;
    });

    try {
      String result;
      switch (mode) {
        case 'AES':
          result = await compute(_decryptAesTask, [cipher, key]);
          break;
        case 'RSA':
          result = await compute(_decryptRsaTask, [cipher, key]);
          break;
        case 'HYBRID':
          result = await compute(_decryptHybridTask, [cipher, key]);
          break;
        default:
          throw Exception("Unknown mode.");
      }
      if (!mounted || _disposed || runId != _decryptId) return;
      setState(() {
        _decryptedResult = result;
        _isDecrypting = false;
      });
      CustomAlert.show(context,
          message: "Text decrypted successfully!", type: 'success');
    } catch (e) {
      if (!mounted || _disposed || runId != _decryptId) return;
      setState(() => _isDecrypting = false);
      CustomAlert.show(context, message: e.toString(), type: 'error');
    }
  }

  Future<void> _copyResult(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "Copied!", type: 'success');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final tabContent = TabBarView(
      controller: _tabController,
      children: [_buildEncryptTab(), _buildDecryptTab()],
    );

    if (widget.embedded) {
      return Column(
        children: [
          TabBar(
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
              Tab(text: 'ENCRYPT', icon: Icon(Icons.lock, size: 16)),
              Tab(text: 'DECRYPT', icon: Icon(Icons.lock_open, size: 16)),
            ],
          ),
          Expanded(child: tabContent),
        ],
      );
    }

    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'TEXT ENCRYPTION',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: tabContent,
    );
  }

  Widget _buildEncryptTab() {
    final publicIds = _publicContacts.map((c) => c.id).toSet();
    final String? validSelection;
    if (_selectedEncryptContactId == '__manual__') {
      validSelection = '__manual__';
    } else if (_selectedEncryptContactId != null &&
        publicIds.contains(_selectedEncryptContactId)) {
      validSelection = _selectedEncryptContactId;
    } else {
      validSelection = null;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ENCRYPTION MODE',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          _buildModeSelector(_encryptMode, (v) {
            setState(() {
              _encryptMode = v;
              _encryptedResult = null;
              _selectedEncryptContactId = null;
              _encKeyController.clear();
            });
            _refreshDropdowns();
          }),
          const SizedBox(height: 16),
          _buildModeHint(_encryptMode, isEncrypt: true),
          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PLAIN TEXT',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                "${_plainController.text.length} chars",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildTextFieldWithClear(
            controller: _plainController,
            hint: _encryptMode == 'RSA'
                ? 'Text (max ~190 chars for RSA)'
                : 'Enter the text you want to encrypt...',
            maxLines: 5,
            onClear: () {
              _plainController.clear();
              setState(() {});
            },
          ),
          const SizedBox(height: 16),

          if (_encryptMode == 'AES') ...[
            const Text(
              'PASSWORD (MIN 8 CHARS)',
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
              controller: _encKeyController,
              obscureText: _obscureEncKey,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.white,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Enter a strong password...',
                hintStyle: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                  fontSize: 12,
                ),
                filled: true,
                fillColor:
                SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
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
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_encKeyController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: SecureSphereColors.paleSlate,
                          size: 18,
                        ),
                        onPressed: () {
                          _encKeyController.clear();
                          setState(() {});
                        },
                        tooltip: 'Clear',
                      ),
                    IconButton(
                      icon: Icon(
                        _obscureEncKey
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: SecureSphereColors.paleSlate,
                        size: 18,
                      ),
                      onPressed: () =>
                          setState(() => _obscureEncKey = !_obscureEncKey),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                const Text(
                  'RECIPIENT PUBLIC KEY',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _refreshDropdowns,
                  icon: const Icon(
                    Icons.refresh,
                    color: SecureSphereColors.pacificBlue,
                    size: 14,
                  ),
                  label: const Text(
                    'REFRESH',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _publicContacts.isEmpty
                      ? Colors.amber.withValues(alpha: 0.3)
                      : SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: validSelection,
                  isExpanded: true,
                  dropdownColor: SecureSphereColors.prussianBlue,
                  hint: Text(
                    _publicContacts.isEmpty
                        ? '⚠ No public keys saved yet'
                        : "Select a contact's PUBLIC key",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: _publicContacts.isEmpty
                          ? Colors.amber
                          : SecureSphereColors.paleSlate,
                      fontSize: 12,
                    ),
                  ),
                  icon: const Icon(
                    Icons.arrow_drop_down,
                    color: SecureSphereColors.paleSlate,
                  ),
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                    fontSize: 13,
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: '__manual__',
                      child: Row(
                        children: [
                          Icon(Icons.edit, color: Colors.amber, size: 16),
                          SizedBox(width: 8),
                          Text(
                            '— Paste manually —',
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: Colors.amber,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ..._publicContacts.map(
                          (c) => DropdownMenuItem<String>(
                        value: c.id,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.public,
                              color: Colors.greenAccent,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              c.name,
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _selectedEncryptContactId = v;
                      if (v == '__manual__') {
                        _encKeyController.clear();
                      } else if (v != null) {
                        final contact =
                        _publicContacts.firstWhere((c) => c.id == v);
                        _encKeyController.text = _cleanKey(contact.key);
                      }
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),

            _buildTextFieldWithClear(
              controller: _encKeyController,
              hint: 'Paste public key (PEM or base64)...',
              maxLines: 5,
              isMonospace: true,
              onClear: () {
                _encKeyController.clear();
                setState(() {});
              },
              onPasteOrChange: () {
                final cleaned = _cleanKey(_encKeyController.text);
                if (cleaned !=
                    _encKeyController.text.replaceAll(RegExp(r'\s'), '')) {
                  _encKeyController.text = cleaned;
                  _encKeyController.selection =
                      TextSelection.collapsed(offset: cleaned.length);
                }
              },
            ),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isEncrypting ? null : _encrypt,
              icon: const Icon(Icons.lock, color: Colors.black),
              label: Text(
                _isEncrypting ? 'ENCRYPTING...' : 'ENCRYPT',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black,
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
          if (_encryptedResult != null) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ENCRYPTED RESULT',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.greenAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.copy,
                        color: Colors.greenAccent,
                        size: 18,
                      ),
                      onPressed: () => _copyResult(_encryptedResult!),
                      tooltip: 'Copy',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: SecureSphereColors.paleSlate,
                        size: 18,
                      ),
                      onPressed: () =>
                          setState(() => _encryptedResult = null),
                      tooltip: 'Clear result',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.greenAccent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.greenAccent.withValues(alpha: 0.3),
                ),
              ),
              child: SelectableText(
                _encryptedResult!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontFamily: 'monospace',
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDecryptTab() {
    String? validSelection;
    if (_selectedDecryptKeyId == '__manual__') {
      validSelection = '__manual__';
    } else if (_selectedDecryptKeyId != null) {
      if (_selectedDecryptKeyId!.startsWith('mykey_')) {
        final id = _selectedDecryptKeyId!.replaceFirst('mykey_', '');
        if (_myKeys.any((k) => k.id == id)) {
          validSelection = _selectedDecryptKeyId;
        }
      } else if (_selectedDecryptKeyId!.startsWith('contact_')) {
        final id = _selectedDecryptKeyId!.replaceFirst('contact_', '');
        if (_privateContacts.any((c) => c.id == id)) {
          validSelection = _selectedDecryptKeyId;
        }
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ENCRYPTION MODE',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          _buildModeSelector(_decryptMode, (v) {
            setState(() {
              _decryptMode = v;
              _decryptedResult = null;
              _selectedDecryptKeyId = null;
              _decKeyController.clear();
            });
            _refreshDropdowns();
          }),
          const SizedBox(height: 16),
          _buildModeHint(_decryptMode, isEncrypt: false),
          const SizedBox(height: 20),

          const Text(
            'ENCRYPTED TEXT',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          _buildTextFieldWithClear(
            controller: _cipherController,
            hint: 'Paste the encrypted Base64 text here...',
            maxLines: 5,
            isMonospace: true,
            onClear: () {
              _cipherController.clear();
              setState(() {});
            },
          ),
          const SizedBox(height: 16),

          if (_decryptMode == 'AES') ...[
            const Text(
              'PASSWORD',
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
              controller: _decKeyController,
              obscureText: _obscureDecKey,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.white,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Enter the password...',
                hintStyle: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                  fontSize: 12,
                ),
                filled: true,
                fillColor:
                SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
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
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_decKeyController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: SecureSphereColors.paleSlate,
                          size: 18,
                        ),
                        onPressed: () {
                          _decKeyController.clear();
                          setState(() {});
                        },
                        tooltip: 'Clear',
                      ),
                    IconButton(
                      icon: Icon(
                        _obscureDecKey
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: SecureSphereColors.paleSlate,
                        size: 18,
                      ),
                      onPressed: () =>
                          setState(() => _obscureDecKey = !_obscureDecKey),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                const Text(
                  'YOUR PRIVATE KEY',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _refreshDropdowns,
                  icon: const Icon(
                    Icons.refresh,
                    color: SecureSphereColors.pacificBlue,
                    size: 14,
                  ),
                  label: const Text(
                    'REFRESH',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (_myKeys.isEmpty && _privateContacts.isEmpty)
                      ? Colors.amber.withValues(alpha: 0.3)
                      : SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: validSelection,
                  isExpanded: true,
                  dropdownColor: SecureSphereColors.prussianBlue,
                  hint: Text(
                    (_myKeys.isEmpty && _privateContacts.isEmpty)
                        ? '⚠ No private keys saved yet'
                        : 'Select a PRIVATE key',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: (_myKeys.isEmpty && _privateContacts.isEmpty)
                          ? Colors.amber
                          : SecureSphereColors.paleSlate,
                      fontSize: 12,
                    ),
                  ),
                  icon: const Icon(
                    Icons.arrow_drop_down,
                    color: SecureSphereColors.paleSlate,
                  ),
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                    fontSize: 13,
                  ),
                  items: [
                    const DropdownMenuItem<String>(
                      value: '__manual__',
                      child: Row(
                        children: [
                          Icon(Icons.edit, color: Colors.amber, size: 16),
                          SizedBox(width: 8),
                          Text(
                            '— Paste manually —',
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: Colors.amber,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ..._myKeys.map(
                          (k) => DropdownMenuItem<String>(
                        value: 'mykey_${k.id}',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.vpn_key,
                              color: SecureSphereColors.pacificBlue,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'My Key: ${k.name}',
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ..._privateContacts.map(
                          (c) => DropdownMenuItem<String>(
                        value: 'contact_${c.id}',
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person,
                              color: Colors.redAccent,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              c.name,
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _selectedDecryptKeyId = v;
                      if (v == '__manual__') {
                        _decKeyController.clear();
                      } else if (v != null && v.startsWith('mykey_')) {
                        final id = v.replaceFirst('mykey_', '');
                        final key = _myKeys.firstWhere((k) => k.id == id);
                        _decKeyController.text = _cleanKey(key.privateKey);
                      } else if (v != null && v.startsWith('contact_')) {
                        final id = v.replaceFirst('contact_', '');
                        final contact =
                        _privateContacts.firstWhere((c) => c.id == id);
                        _decKeyController.text = _cleanKey(contact.key);
                      }
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),

            _buildTextFieldWithClear(
              controller: _decKeyController,
              hint: 'Paste private key (PEM or base64)...',
              maxLines: 5,
              isMonospace: true,
              onClear: () {
                _decKeyController.clear();
                setState(() {});
              },
              onPasteOrChange: () {
                final cleaned = _cleanKey(_decKeyController.text);
                if (cleaned !=
                    _decKeyController.text.replaceAll(RegExp(r'\s'), '')) {
                  _decKeyController.text = cleaned;
                  _decKeyController.selection =
                      TextSelection.collapsed(offset: cleaned.length);
                }
              },
            ),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isDecrypting ? null : _decrypt,
              icon: const Icon(Icons.lock_open, color: Colors.black),
              label: Text(
                _isDecrypting ? 'DECRYPTING...' : 'DECRYPT',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.laserGreen,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          if (_decryptedResult != null) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'DECRYPTED TEXT',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.greenAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.copy,
                        color: Colors.greenAccent,
                        size: 18,
                      ),
                      onPressed: () => _copyResult(_decryptedResult!),
                      tooltip: 'Copy',
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: SecureSphereColors.paleSlate,
                        size: 18,
                      ),
                      onPressed: () =>
                          setState(() => _decryptedResult = null),
                      tooltip: 'Clear result',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.greenAccent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.greenAccent.withValues(alpha: 0.3),
                ),
              ),
              child: SelectableText(
                _decryptedResult!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontFamily: 'monospace',
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTextFieldWithClear({
    required TextEditingController controller,
    required String hint,
    required VoidCallback onClear,
    VoidCallback? onPasteOrChange,
    int maxLines = 1,
    bool isMonospace = false,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      onChanged: (_) {
        onPasteOrChange?.call();
        setState(() {});
      },
      style: TextStyle(
        color: SecureSphereColors.white,
        fontFamily: isMonospace ? 'monospace' : 'Orbitron',
        fontSize: isMonospace ? 11 : 14,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
          fontSize: 12,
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
        suffixIcon: controller.text.isNotEmpty
            ? Align(
          alignment: Alignment.topRight,
          widthFactor: 1,
          heightFactor: 1,
          child: IconButton(
            icon: const Icon(
              Icons.close,
              color: SecureSphereColors.paleSlate,
              size: 18,
            ),
            onPressed: onClear,
            tooltip: 'Clear',
          ),
        )
            : null,
      ),
    );
  }

  Widget _buildModeSelector(String value, ValueChanged<String> onChanged) {
    return Row(
      children: [
        _buildModeChip('AES', 'Password', value, onChanged),
        const SizedBox(width: 8),
        _buildModeChip('RSA', 'RSA Key', value, onChanged),
        const SizedBox(width: 8),
        _buildModeChip('HYBRID', 'Hybrid', value, onChanged),
      ],
    );
  }

  Widget _buildModeChip(
      String mode,
      String label,
      String current,
      ValueChanged<String> cb,
      ) {
    final isSelected = mode == current;
    return Expanded(
      child: GestureDetector(
        onTap: () => cb(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? SecureSphereColors.pacificBlue.withValues(alpha: 0.2)
                : SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? SecureSphereColors.pacificBlue
                  : SecureSphereColors.paleSlate.withValues(alpha: 0.1),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                mode == 'AES'
                    ? Icons.lock
                    : (mode == 'RSA' ? Icons.vpn_key : Icons.bolt),
                color: isSelected
                    ? SecureSphereColors.pacificBlue
                    : SecureSphereColors.paleSlate,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: isSelected
                      ? SecureSphereColors.pacificBlue
                      : SecureSphereColors.paleSlate,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeHint(String mode, {required bool isEncrypt}) {
    String text;
    Color color = SecureSphereColors.paleSlate;
    IconData icon = Icons.info_outline;
    switch (mode) {
      case 'AES':
        text = isEncrypt
            ? 'Both parties need the same password.'
            : 'Enter the same password used to encrypt.';
        break;
      case 'RSA':
        text = isEncrypt
            ? 'Encrypt with the recipient\'s public key. Limited to ~190 chars.'
            : 'Use your private key to decrypt.';
        color = Colors.amber;
        icon = Icons.warning_amber_rounded;
        break;
      default:
        text = isEncrypt
            ? 'Hybrid: unlimited text, only recipient\'s private key decrypts.'
            : 'Use your private key to decrypt.';
        color = Colors.greenAccent;
        icon = Icons.verified;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: color.withValues(alpha: 0.9),
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SAFE TOP-LEVEL ISOLATE TASKS (Must be outside the class)
// ============================================================================

String _encryptAesTask(List<String> args) => encryptAesIsolate(args[0], args[1]);
String _decryptAesTask(List<String> args) => decryptAesIsolate(args[0], args[1]);

String _encryptRsaTask(List<String> args) => encryptRsaIsolate(args[0], args[1]);
String _decryptRsaTask(List<String> args) => decryptRsaIsolate(args[0], args[1]);

String _encryptHybridTask(List<String> args) => encryptHybridIsolate(args[0], args[1]);
String _decryptHybridTask(List<String> args) => decryptHybridIsolate(args[0], args[1]);