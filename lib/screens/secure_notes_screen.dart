import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bcrypt/bcrypt.dart';
import '../theme/custom_colors.dart';
import '../database/database_helper.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';
import '../services/encryption_service.dart';

class SecureNotesScreen extends StatefulWidget {
  const SecureNotesScreen({super.key});

  @override
  State<SecureNotesScreen> createState() => _SecureNotesScreenState();
}

class _SecureNotesScreenState extends State<SecureNotesScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _masterPinController = TextEditingController();
  final _searchController = TextEditingController();

  bool _isAdding = false;
  bool _isInitialLoading = true;
  bool _isUnlocking = false;
  bool _isRestoring = false; // silent session probe
  bool _isUnlocked = false;
  bool _isSaving = false;

  String? _loadError;
  List<Map<String, dynamic>> _notes = [];
  String? _masterHash;
  String _searchQuery = '';

  final Map<int, String> _decryptedTitles = {};

  int _loadId = 0;
  int _saveId = 0;
  int _unlockId = 0;
  bool _disposed = false;

  bool _isCheckingPinInDialog = false;

  Timer? _autoLockTimer;
  static const Duration _autoLockDuration = Duration(minutes: 3);
  static const String _migrationFlagKey = 'notes_migration_done_v1';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FocusScope.of(context).unfocus();
    });
    _boot();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    _saveId++;
    _unlockId++;
    _autoLockTimer?.cancel();
    _titleController.dispose();
    _contentController.dispose();
    _masterPinController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────
  // Auto-lock
  // ─────────────────────────────────────────────────────────────

  void _resetAutoLock() {
    if (!mounted || _disposed) return;
    _autoLockTimer?.cancel();
    _autoLockTimer = Timer(_autoLockDuration, () {
      if (!mounted || _disposed) return;
      EncryptionService.clearSession();
      setState(() {
        _isUnlocked = false;
        _notes = [];
        _decryptedTitles.clear();
        _isAdding = false;
      });
    });
  }

  // ─────────────────────────────────────────────────────────────
  // Boot
  // ─────────────────────────────────────────────────────────────

  Future<void> _boot() async {
    final runId = ++_loadId;
    try {
      final hash = await DatabaseHelper.instance.getMasterPasswordHash();
      if (!mounted || _disposed || runId != _loadId) return;

      setState(() {
        _masterHash = hash;
        _isInitialLoading = false;
        _loadError = null;
      });

      if (hash != null && EncryptionService.hasSessionKey) {
        // Silent session restore — do NOT flash the full-screen loader.
        setState(() => _isRestoring = true);

        await _runMigrationIfNeeded();
        if (!mounted || _disposed || runId != _loadId) return;

        final probeOk = await _probeSession();
        if (!mounted || _disposed || runId != _loadId) return;

        if (probeOk) {
          await _loadNotes();
          if (!mounted || _disposed || runId != _loadId) return;
          setState(() {
            _isUnlocked = true;
            _isRestoring = false;
          });
          _resetAutoLock();
        } else {
          EncryptionService.clearSession();
          setState(() {
            _isUnlocked = false;
            _isRestoring = false;
          });
        }
      }
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _isInitialLoading = false;
        _isRestoring = false;
        _loadError = e.toString();
      });
    }
  }

  Future<bool> _probeSession() async {
    final all = await DatabaseHelper.instance.getNotes();
    if (all.isEmpty) return true;
    final probe = await EncryptionService.decrypt(all.first['title'] as String);
    return !probe.startsWith("⚠️");
  }

  // ─────────────────────────────────────────────────────────────
  // Unlock
  // ─────────────────────────────────────────────────────────────

  void _promptForPin() {
    if (_masterHash == null) {
      CustomAlert.show(context,
          message: "Please set up a Master PIN in the Vault first.",
          type: 'warning');
      return;
    }

    _masterPinController.clear();
    _isCheckingPinInDialog = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: SecureSphereColors.prussianBlue,
          title: const Text('Enter Master PIN',
              style: TextStyle(
                  color: SecureSphereColors.white,
                  fontFamily: 'Orbitron')),
          content: TextField(
            controller: _masterPinController,
            obscureText: true,
            enabled: !_isCheckingPinInDialog,
            autofocus: true,
            style: const TextStyle(
                color: SecureSphereColors.white, fontFamily: 'Orbitron'),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              filled: true,
              fillColor: SecureSphereColors.inkBlack,
              hintText: 'Master PIN',
              hintStyle: TextStyle(
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
                  fontFamily: 'Orbitron'),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none),
            ),
            onSubmitted: (_) {
              // Trigger same handler as UNLOCK button.
              // (Nested function for clarity.)
              _submitPinFromDialog(dialogCtx, setDialogState);
            },
          ),
          actions: [
            TextButton(
              onPressed: _isCheckingPinInDialog
                  ? null
                  : () => Navigator.pop(dialogCtx),
              child: const Text('CANCEL',
                  style: TextStyle(
                      color: SecureSphereColors.paleSlate,
                      fontFamily: 'Orbitron')),
            ),
            TextButton(
              onPressed: _isCheckingPinInDialog
                  ? null
                  : () => _submitPinFromDialog(dialogCtx, setDialogState),
              child: _isCheckingPinInDialog
                  ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: SecureSphereColors.pacificBlue))
                  : const Text('UNLOCK',
                  style: TextStyle(
                      color: SecureSphereColors.pacificBlue,
                      fontFamily: 'Orbitron')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitPinFromDialog(
      BuildContext dialogCtx, StateSetter setDialogState) async {
    final entered = _masterPinController.text;
    if (entered.isEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setDialogState(() => _isCheckingPinInDialog = true);

    final isMatch = await compute(
        _checkBcryptTask, {'pin': entered, 'hash': _masterHash!});

    if (!mounted || _disposed) return;
    setDialogState(() => _isCheckingPinInDialog = false);

    if (!isMatch) {
      CustomAlert.show(context,
          message: "Incorrect Master PIN.", type: 'error');
      return;
    }

    Navigator.pop(dialogCtx);
    await _unlockAndLoad(entered);
  }

  Future<void> _unlockAndLoad(String pin) async {
    final runId = ++_unlockId;
    setState(() => _isUnlocking = true);

    try {
      await EncryptionService.setMasterPin(pin)
          .timeout(const Duration(seconds: 15));
      if (!mounted || _disposed || runId != _unlockId) return;

      await _runMigrationIfNeeded();
      if (!mounted || _disposed || runId != _unlockId) return;

      await _loadNotes();
      if (!mounted || _disposed || runId != _unlockId) return;

      setState(() {
        _isUnlocked = true;
        _isUnlocking = false;
      });
      _resetAutoLock();
    } catch (e) {
      if (!mounted || _disposed || runId != _unlockId) return;
      EncryptionService.clearSession();
      setState(() => _isUnlocking = false);
      CustomAlert.show(context,
          message: "Unlock failed: $e", type: 'error');
    } finally {
      // Guard against a timeout leaving the loader stuck.
      if (mounted && !_disposed && runId == _unlockId && _isUnlocking) {
        setState(() => _isUnlocking = false);
      }
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Migration
  // ─────────────────────────────────────────────────────────────

  Future<void> _runMigrationIfNeeded() async {
    final done = await DatabaseHelper.instance.getMeta(_migrationFlagKey);
    if (done == '1') return;

    final legacyExists = await EncryptionService.hasLegacyKey();
    if (!legacyExists) {
      await DatabaseHelper.instance.setMeta(_migrationFlagKey, '1');
      return;
    }

    final notes = await DatabaseHelper.instance.getNotes();
    for (final note in notes) {
      final id = note['id'] as int;
      final title = note['title'] as String;
      final content = note['encryptedContent'] as String;

      final newTitle = (await EncryptionService.migrateOne(title)) ?? title;
      final newContent =
          (await EncryptionService.migrateOne(content)) ?? content;

      if (newTitle != title || newContent != content) {
        await DatabaseHelper.instance.updateNoteEncryptedFields(id,
            title: newTitle, encryptedContent: newContent);
      }
    }

    await EncryptionService.purgeLegacyKey();
    await DatabaseHelper.instance.setMeta(_migrationFlagKey, '1');
  }

  // ─────────────────────────────────────────────────────────────
  // Load notes
  // ─────────────────────────────────────────────────────────────

  Future<void> _loadNotes() async {
    final runId = ++_loadId;
    try {
      final notes = await DatabaseHelper.instance.getNotes();
      if (!mounted || _disposed || runId != _loadId) return;

      final temp = <int, String>{};
      for (final note in notes) {
        final id = note['id'] as int;
        temp[id] = await EncryptionService.decrypt(note['title'] as String);
        if (!mounted || _disposed || runId != _loadId) return;
      }

      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _decryptedTitles
          ..clear()
          ..addAll(temp);
        _notes = notes;
        _isInitialLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _isInitialLoading = false;
        _loadError = e.toString();
      });
    }
  }

  List<Map<String, dynamic>> get _filteredNotes {
    if (_searchQuery.isEmpty) return _notes;
    return _notes.where((note) {
      final title = _decryptedTitles[note['id']] ?? '';
      return title.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  String _formatModifiedTime(String? createdAt) {
    if (createdAt == null) return '—';
    try {
      final dt = DateTime.parse(createdAt);
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inHours < 1) return '${diff.inMinutes}m ago';
      if (diff.inDays < 1) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${months[dt.month - 1]} ${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return '—';
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Save / open / delete
  // ─────────────────────────────────────────────────────────────

  Future<void> _saveNote() async {
    if (_titleController.text.isEmpty || _contentController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Please fill in all fields.", type: 'warning');
      return;
    }
    if (_isSaving) return;
    _isSaving = true;

    final titleText = _titleController.text.trim();
    final contentText = _contentController.text;

    FocusManager.instance.primaryFocus?.unfocus();
    final runId = ++_saveId;

    try {
      final encTitle = await EncryptionService.encrypt(titleText);
      if (!mounted || _disposed || runId != _saveId) return;
      final encContent = await EncryptionService.encrypt(contentText);
      if (!mounted || _disposed || runId != _saveId) return;

      await DatabaseHelper.instance.insertNote({
        'title': encTitle,
        'encryptedContent': encContent,
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (!mounted || _disposed || runId != _saveId) return;

      _titleController.clear();
      _contentController.clear();
      setState(() => _isAdding = false);

      await _loadNotes();
      if (!mounted || _disposed || runId != _saveId) return;

      _resetAutoLock();
      CustomAlert.show(context,
          message: "Note Encrypted & Saved!", type: 'success');
    } catch (e) {
      if (!mounted || _disposed || runId != _saveId) return;
      CustomAlert.show(context,
          message: "Failed to save: $e", type: 'error');
    } finally {
      _isSaving = false;
    }
  }

  Future<void> _showDecryptedContent(Map<String, dynamic> note) async {
    try {
      final decryptedTitle =
      await EncryptionService.decrypt(note['title'] as String);
      if (!mounted || _disposed) return;

      final decryptedContent =
      await EncryptionService.decrypt(note['encryptedContent'] as String);
      if (!mounted || _disposed) return;

      _resetAutoLock();

      final isTitleBroken = decryptedTitle.startsWith("⚠️");
      final isContentBroken = decryptedContent.startsWith("⚠️");

      if (isTitleBroken || isContentBroken) {
        showDialog(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            backgroundColor: SecureSphereColors.prussianBlue,
            title: const Row(
              children: [
                Icon(Icons.error_outline,
                    color: Colors.redAccent, size: 22),
                SizedBox(width: 8),
                Text('Decryption Failed',
                    style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Orbitron',
                        fontSize: 16)),
              ],
            ),
            content: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    "This note was saved with a different encryption key. It may be from an older version of the app.",
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontFamily: 'Orbitron')),
                SizedBox(height: 12),
                Text(
                    "You can safely delete this note and re-save it. New notes will work correctly.",
                    style: TextStyle(
                        color: Color(0xFF8E9AAF),
                        fontSize: 12,
                        fontFamily: 'Orbitron')),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.pop(dialogCtx);
                  try {
                    await DatabaseHelper.instance
                        .deleteNote(note['id'] as int);
                    if (!mounted || _disposed) return;
                    _decryptedTitles.remove(note['id'] as int);
                    await _loadNotes();
                  } catch (e) {
                    if (!mounted || _disposed) return;
                    CustomAlert.show(context,
                        message: "Delete failed: $e", type: 'error');
                  }
                },
                child: const Text('DELETE NOTE',
                    style: TextStyle(
                        color: Colors.redAccent,
                        fontFamily: 'Orbitron')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('CLOSE',
                    style: TextStyle(
                        color: SecureSphereColors.pacificBlue,
                        fontFamily: 'Orbitron')),
              ),
            ],
          ),
        );
        return;
      }

      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: SecureSphereColors.prussianBlue,
          title: Text(decryptedTitle,
              style: const TextStyle(
                  color: SecureSphereColors.white,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Orbitron')),
          content: SingleChildScrollView(
            child: Text(decryptedContent,
                style: const TextStyle(
                    color: SecureSphereColors.laserGreen,
                    fontFamily: 'Orbitron')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('CLOSE',
                  style: TextStyle(
                      color: SecureSphereColors.pacificBlue,
                      fontFamily: 'Orbitron')),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Could not open note: $e", type: 'error');
    }
  }

  Future<void> _deleteNote(Map<String, dynamic> note) async {
    try {
      await DatabaseHelper.instance.deleteNote(note['id'] as int);
      if (!mounted || _disposed) return;
      _decryptedTitles.remove(note['id'] as int);
      await _loadNotes();
    } catch (e) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Delete failed: $e", type: 'error');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      extendBodyBehindAppBar: _isUnlocked && !_isUnlocking,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.lock_outline,
                color: SecureSphereColors.pacificBlue, size: 20),
            SizedBox(width: 8),
            Text('SECURE NOTES',
                style: TextStyle(
                    fontFamily: 'Orbitron',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.0,
                    color: SecureSphereColors.white)),
          ],
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _buildBodyContent(),
      ),
    );
  }

  Widget _buildBodyContent() {
    if (_isInitialLoading) {
      return const CustomLoader(
          key: ValueKey('notes-loader'), state: LoaderState.loading);
    }

    if (_loadError != null) {
      return CustomLoader(
        key: const ValueKey('notes-error'),
        state: LoaderState.error,
        errorMessage: _loadError,
        onRetry: () {
          setState(() {
            _isInitialLoading = true;
            _loadError = null;
          });
          _boot();
        },
      );
    }

    if (_masterHash == null) {
      return _buildNoPinView();
    }

    // Only show the full-screen loader when the user explicitly
    // tapped unlock. Silent session restore uses a subtle spinner.
    if (_isUnlocking) {
      return const CustomLoader(
        key: ValueKey('notes-unlocking'),
        state: LoaderState.loading,
      );
    }

    if (!_isUnlocked) {
      return _buildLockedView();
    }

    return _buildContent();
  }

  Widget _buildNoPinView() {
    return Center(
      key: const ValueKey('notes-no-pin'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.shield_outlined,
                color: SecureSphereColors.paleSlate, size: 80),
            const SizedBox(height: 24),
            const Text('VAULT NOT INITIALIZED',
                style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            const Text(
                'You need to set up a Master PIN in the Vault before you can save encrypted notes.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 13)),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: SecureSphereColors.pacificBlue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                child: const Text('GO BACK TO VAULT',
                    style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.inkBlack,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLockedView() {
    return Center(
      key: const ValueKey('notes-locked'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock,
                color: SecureSphereColors.pacificBlue, size: 80),
            const SizedBox(height: 24),
            const Text('NOTES LOCKED',
                style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Enter your Master PIN to decrypt your notes.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 14)),
            const SizedBox(height: 32),
            SizedBox(
              width: 200,
              height: 50,
              child: ElevatedButton(
                onPressed: _isRestoring ? null : _promptForPin,
                style: ElevatedButton.styleFrom(
                    backgroundColor: SecureSphereColors.pacificBlue),
                child: _isRestoring
                    ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SecureSphereColors.inkBlack))
                    : const Text('UNLOCK',
                    style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.inkBlack,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final topInset = MediaQuery.of(context).padding.top + 64;
    return Stack(
      key: const ValueKey('notes-content'),
      children: [
        const Positioned.fill(child: CustomPaint(painter: _ScanlinePainter())),
        SingleChildScrollView(
          padding:
          EdgeInsets.only(top: topInset, left: 20, right: 20, bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isAdding) _buildNewNoteButton(),
              if (_isAdding) _buildAddNoteForm(),
              const SizedBox(height: 20),
              _buildSearchBar(),
              const SizedBox(height: 16),
              _buildStatsRow(),
              const SizedBox(height: 20),
              if (_filteredNotes.isEmpty)
                _buildEmptyState()
              else
                ..._filteredNotes.map(_buildNoteCard),
              const SizedBox(height: 24),
              _buildBottomStatusBar(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNewNoteButton() {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        color: SecureSphereColors.pacificBlue.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border:
        Border.all(color: SecureSphereColors.pacificBlue, width: 1.4),
        boxShadow: [
          BoxShadow(
              color: SecureSphereColors.pacificBlue.withValues(alpha: 0.25),
              blurRadius: 14,
              spreadRadius: 0.5)
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            _resetAutoLock();
            setState(() => _isAdding = true);
          },
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add,
                  color: SecureSphereColors.pacificBlue, size: 20),
              SizedBox(width: 8),
              Text('NEW SECURE NOTE',
                  style: TextStyle(
                      color: SecureSphereColors.pacificBlue,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                      fontFamily: 'Orbitron',
                      fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddNoteForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('TITLE',
            style: TextStyle(
                color: SecureSphereColors.paleSlate,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                fontFamily: 'Orbitron')),
        const SizedBox(height: 8),
        _buildTextField(_titleController, 'e.g., Bank Details'),
        const SizedBox(height: 16),
        const Text('CONTENT',
            style: TextStyle(
                color: SecureSphereColors.paleSlate,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                fontFamily: 'Orbitron')),
        const SizedBox(height: 8),
        _buildTextField(_contentController, 'Write your secret note here...',
            maxLines: 6),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _isAdding = false),
                style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                        color: SecureSphereColors.paleSlate),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 8)),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('CANCEL',
                      maxLines: 1,
                      style: TextStyle(
                          color: SecureSphereColors.paleSlate,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                          fontFamily: 'Orbitron')),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveNote,
                style: ElevatedButton.styleFrom(
                    backgroundColor: SecureSphereColors.laserGreen,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 8)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      _isSaving ? 'SAVING...' : 'SAVE ENCRYPTED',
                      maxLines: 1,
                      style: const TextStyle(
                          color: SecureSphereColors.inkBlack,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                          fontFamily: 'Orbitron')),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
          color: SecureSphereColors.prussianBlue.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.12))),
      child: TextField(
        controller: _searchController,
        onChanged: (v) {
          _resetAutoLock();
          setState(() => _searchQuery = v);
        },
        style: const TextStyle(
            color: SecureSphereColors.white,
            fontFamily: 'Orbitron',
            fontSize: 13),
        decoration: InputDecoration(
          hintText: 'SEARCH ENCRYPTED NOTES...',
          hintStyle: TextStyle(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
              fontFamily: 'Orbitron',
              fontSize: 12,
              letterSpacing: 1.0),
          prefixIcon: const Icon(Icons.lock_outline,
              color: SecureSphereColors.paleSlate, size: 18),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            icon: const Icon(Icons.close,
                color: SecureSphereColors.paleSlate, size: 18),
            onPressed: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          )
              : const Icon(Icons.search,
              color: SecureSphereColors.paleSlate, size: 18),
          filled: false,
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                  color: SecureSphereColors.pacificBlue, width: 1.5)),
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
            child: _buildStatBox(
                label: 'ACTIVE VAULTS',
                value: _notes.length.toString().padLeft(2, '0'),
                valueColor: SecureSphereColors.pacificBlue)),
        const SizedBox(width: 8),
        Expanded(
            child: _buildStatBox(
                label: 'ENCRYPTION',
                value: '99.9%',
                valueColor: SecureSphereColors.pacificBlue)),
        const SizedBox(width: 8),
        Expanded(
            child: _buildStatBox(
                label: 'CIPHER',
                value: 'GCM-256',
                valueColor: SecureSphereColors.pacificBlue)),
      ],
    );
  }

  Widget _buildStatBox(
      {required String label,
        required String value,
        required Color valueColor}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
          color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.1))),
      child: Column(
        children: [
          Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 9,
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                  letterSpacing: 1.0)),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: valueColor)),
        ],
      ),
    );
  }

  Widget _buildNoteCard(Map<String, dynamic> note) {
    final noteId = note['id'] as int;
    final displayTitle = _decryptedTitles[noteId] ?? "Decrypting...";
    final isBroken = displayTitle.startsWith("⚠️");
    final modifiedTime = _formatModifiedTime(note['createdAt'] as String?);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.06))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (isBroken)
                      const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(Icons.warning_amber_rounded,
                              color: Colors.redAccent, size: 16)),
                    Expanded(
                      child: Text(
                        isBroken ? "Corrupted Note" : displayTitle,
                        style: TextStyle(
                            color: isBroken
                                ? Colors.redAccent
                                : SecureSphereColors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            fontFamily: 'Orbitron',
                            letterSpacing: 0.5),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                        isBroken ? Icons.error_outline : Icons.lock,
                        color: isBroken
                            ? Colors.redAccent
                            : SecureSphereColors.paleSlate,
                        size: 12),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        isBroken
                            ? 'Cannot decrypt — delete to fix'
                            : 'Encrypted Content · Modified $modifiedTime',
                        style: TextStyle(
                            color: isBroken
                                ? Colors.redAccent.withValues(alpha: 0.7)
                                : SecureSphereColors.paleSlate
                                .withValues(alpha: 0.6),
                            fontSize: 11,
                            fontFamily: 'Orbitron'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints:
                const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: Icon(
                    isBroken
                        ? Icons.broken_image_outlined
                        : Icons.lock_open,
                    color: isBroken
                        ? Colors.grey
                        : SecureSphereColors.pacificBlue,
                    size: 20),
                onPressed:
                isBroken ? null : () => _showDecryptedContent(note),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints:
                const BoxConstraints(minWidth: 40, minHeight: 40),
                icon: const Icon(Icons.delete_outline,
                    color: SecureSphereColors.alertRed, size: 20),
                onPressed: () => _deleteNote(note),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.lock_outline,
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.3),
                size: 48),
            const SizedBox(height: 12),
            Text('No encrypted notes found.',
                style: TextStyle(
                    color:
                    SecureSphereColors.paleSlate.withValues(alpha: 0.5),
                    fontFamily: 'Orbitron',
                    fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomStatusBar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
          color: SecureSphereColors.prussianBlue.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.08))),
      child: Row(
        children: [
          Icon(Icons.shield_outlined,
              size: 14,
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.5)),
          const SizedBox(width: 8),
          Expanded(
              child: Text(
                  'SECURE ENCLAVE STORAGE // AUTO-LOCK TIMEOUT: 3M',
                  style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontSize: 9,
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.4),
                      letterSpacing: 1.0))),
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String hint,
      {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      onChanged: (_) => _resetAutoLock(),
      style: const TextStyle(
          color: SecureSphereColors.white,
          fontFamily: 'Orbitron',
          fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
            color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
            fontSize: 13,
            fontFamily: 'Orbitron'),
        filled: true,
        fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
                color: SecureSphereColors.pacificBlue, width: 1.5)),
      ),
    );
  }
}

class _ScanlinePainter extends CustomPainter {
  const _ScanlinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    const spacing = 14.0;
    const radius = 1.0;
    final fadeHeight = size.height * 0.35;

    for (double y = spacing; y < fadeHeight; y += spacing) {
      paint.color = const Color(0xFF00E5FF)
          .withValues(alpha: 0.18 * (1 - y / fadeHeight));
      for (double x = spacing; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

bool _checkBcryptTask(Map<String, String> args) {
  return BCrypt.checkpw(args['pin']!, args['hash']!);
}