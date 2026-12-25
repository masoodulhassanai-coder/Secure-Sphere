import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/custom_colors.dart';
import '../services/contacts_storage.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> with AutomaticKeepAliveClientMixin {
  final _storage = ContactsStorage();

  bool _isLoading = true;
  bool _isRefreshing = false; // New state for the manual refresh button
  List<Contact> _contacts = [];

  int _loadId = 0;
  bool _disposed = false;
  bool _migrated = false;

  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);
  bool _wasVisible = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.of(context);
    if (!_wasVisible && isVisible) {
      final since = DateTime.now().difference(_lastRefresh);
      if (since.inSeconds >= 1) {
        _load(isRefresh: true);
      }
    }
    _wasVisible = isVisible;
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    super.dispose();
  }

  Future<void> _load({bool isRefresh = false}) async {
    final runId = ++_loadId;

    if (isRefresh) {
      if (mounted) setState(() => _isRefreshing = true);
    } else {
      if (mounted) setState(() => _isLoading = true);
    }

    if (!_migrated) {
      try {
        await _storage.migrateOldContacts();
        _migrated = true;
      } catch (_) {}
    }

    final contacts = await _storage.getAll();

    if (!mounted || _disposed || runId != _loadId) return;

    _lastRefresh = DateTime.now();
    setState(() {
      _contacts = contacts;
      _isLoading = false;
      _isRefreshing = false;
    });
  }

  String _stripPemHeaders(String pem) {
    return pem
        .replaceAll(RegExp(r'-----BEGIN [A-Z ]+-----'), '')
        .replaceAll(RegExp(r'-----END [A-Z ]+-----'), '')
        .replaceAll(RegExp(r'\s'), '')
        .trim();
  }

  Future<void> _addContact() async {
    final nameController = TextEditingController();
    final keyController = TextEditingController();
    String keyType = 'public';

    final result = await showDialog<bool>(
      context: context,
      // 👇 FIX: Allows dialog to resize when keyboard opens
      builder: (context) => AlertDialog(
        backgroundColor: SecureSphereColors.prussianBlue,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text(
          'Add Contact Key',
          style: TextStyle(
            color: Colors.white,
            fontFamily: 'Orbitron',
            fontSize: 16,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white),
                decoration: _dialogInputDecoration('Contact Name', 'e.g., "John"'),
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'KEY TYPE',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => keyType = 'public'),
                      child: _buildKeyTypeBox('Public', Icons.public, keyType == 'public', Colors.greenAccent),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => keyType = 'private'),
                      child: _buildKeyTypeBox('Private', Icons.lock, keyType == 'private', Colors.redAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: keyController,
                maxLines: 5,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
                decoration: _dialogInputDecoration(
                  keyType == 'public' ? 'Public Key' : 'Private Key',
                  'Paste key here...',
                ),
              ),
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
            child: const Text('SAVE', style: TextStyle(fontFamily: 'Orbitron', color: SecureSphereColors.pacificBlue)),
          ),
        ],
      ),
    );

    if (result != true) return;

    final name = nameController.text.trim();
    final rawKey = _stripPemHeaders(keyController.text);

    if (rawKey.isEmpty) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context, message: "Key cannot be empty.", type: 'warning');
      return;
    }

    if (_contacts.any((c) => c.name.toLowerCase() == name.toLowerCase() && c.keyType == keyType)) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context, message: "A $keyType key named '$name' already exists.", type: 'warning');
      return;
    }

    final success = await _storage.addContact(name: name, key: rawKey, keyType: keyType);
    if (!success) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context, message: "Could not save. Limit reached.", type: 'warning');
      return;
    }

    await _load(isRefresh: true);
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "Contact '$name' saved!", type: 'success');
  }

  Widget _buildKeyTypeBox(String label, IconData icon, bool isSelected, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSelected ? color : Colors.white24,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: isSelected ? color : Colors.white54, size: 18),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: isSelected ? color : Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteContact(Contact contact) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SecureSphereColors.prussianBlue,
        title: Text(
          'Delete "${contact.name}"?',
          style: const TextStyle(fontFamily: 'Orbitron', color: Colors.white, fontSize: 16),
        ),
        content: const Text(
          'The key will be removed.',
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

    try {
      await _storage.deleteContact(contact.id);
      await _load(isRefresh: true);
    } catch (e) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context, message: "Delete failed: $e", type: 'error');
    }
  }

  Future<void> _copyKey(Contact contact) async {
    final rawKey = _stripPemHeaders(contact.key);
    await Clipboard.setData(ClipboardData(text: rawKey));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "${contact.name}'s key copied!", type: 'success');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _isLoading ? _buildLoading() : _buildContent(),
    );
  }

  Widget _buildLoading() {
    return const CustomLoader(key: ValueKey('contacts-loader'), state: LoaderState.loading);
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('contacts-content'),
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _addContact,
              icon: const Icon(Icons.person_add, color: Colors.black),
              label: const Text(
                'ADD CONTACT KEY',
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
          const SizedBox(height: 16),

          // 👇 FIX: Inline Refresh spinner (no screen flash)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _isRefreshing ? null : () => _load(isRefresh: true),
              icon: _isRefreshing
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: SecureSphereColors.pacificBlue))
                  : const Icon(Icons.refresh, color: SecureSphereColors.pacificBlue, size: 16),
              label: const Text(
                'REFRESH',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.pacificBlue,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          if (_contacts.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Text(
                  'No contacts yet.',
                  style: TextStyle(fontFamily: 'Orbitron', color: SecureSphereColors.paleSlate, fontSize: 13),
                ),
              ),
            )
          else ...[
            Text(
              'SAVED CONTACTS (${_contacts.length})',
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            ..._contacts.map(_buildContactTile),
          ],
        ],
      ),
    );
  }

  Widget _buildContactTile(Contact contact) {
    final isPublic = contact.isPublic;
    final color = isPublic ? Colors.greenAccent : Colors.redAccent;
    final icon = isPublic ? Icons.public : Icons.lock;
    final rawKey = _stripPemHeaders(contact.key);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              contact.name,
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              contact.keyType.toUpperCase(),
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
                      const SizedBox(height: 2),
                      Text(
                        _formatDate(contact.createdAt),
                        style: const TextStyle(fontFamily: 'Orbitron', color: SecureSphereColors.paleSlate, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.copy, color: color, size: 18),
                  onPressed: () => _copyKey(contact),
                  tooltip: 'Copy key',
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: SecureSphereColors.alertRed, size: 18),
                  onPressed: () => _deleteContact(contact),
                  tooltip: 'Delete',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              constraints: const BoxConstraints(maxHeight: 60),
              decoration: BoxDecoration(
                color: SecureSphereColors.inkBlack.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  rawKey,
                  style: const TextStyle(color: Colors.white54, fontSize: 9, fontFamily: 'monospace', height: 1.4),
                  maxLines: 3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  InputDecoration _dialogInputDecoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontFamily: 'Orbitron', color: Colors.white54),
      hintText: hint,
      hintStyle: const TextStyle(fontFamily: 'Orbitron', color: Colors.white30),
      filled: true,
      fillColor: SecureSphereColors.inkBlack,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
    );
  }
}