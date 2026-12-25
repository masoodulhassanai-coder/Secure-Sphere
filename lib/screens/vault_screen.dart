import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bcrypt/bcrypt.dart';
import '../theme/custom_colors.dart';
import '../database/database_helper.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';
import '../services/encryption_service.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _appController = TextEditingController();
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  final _notesController = TextEditingController();

  final _masterController = TextEditingController();
  final _oldMasterController = TextEditingController();
  final _newMasterController = TextEditingController();

  // ── Core state ──
  bool _isLoading = true;          // initial boot loader
  bool _isUnlocking = false;       // button spinner during crypto phase
  bool _isAdding = false;          // add-item form visible
  bool _isUnlocked = false;        // vault shell visible
  bool _isSetupMode = false;       // no master PIN yet
  bool _isChangingPin = false;     // change-PIN screen visible
  bool _isSaving = false;          // save-item in flight

  /// True while the vault list is being decrypted AFTER the shell
  /// is already visible. Drives the inline shimmer, NOT a full-screen
  /// loader.
  bool _isDecryptingList = false;

  String? _masterHash;
  String? _loadError;
  List<Map<String, dynamic>> _vaultItems = [];

  final Map<int, String> _decryptedAppNames = {};

  // ── Lockout ──
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  Timer? _lockoutTimer;
  int _lastRenderedSecond = -1;

  // ── Run-id guards (cancellation for async safety) ──
  int _loadId = 0;
  int _saveId = 0;
  int _pinId = 0;
  bool _disposed = false;

  static const int _maxAttempts = 5;
  static const List<int> _lockoutSeconds = [30, 60, 120, 300, 3600];
  static const String _migrationFlagKey = 'vault_migration_done_v1';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FocusScope.of(context).unfocus();
    });
    _checkMasterPassword();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    _saveId++;
    _pinId++;
    _lockoutTimer?.cancel();
    EncryptionService.clearSession();
    _appController.dispose();
    _userController.dispose();
    _passController.dispose();
    _notesController.dispose();
    _masterController.dispose();
    _oldMasterController.dispose();
    _newMasterController.dispose();
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════
  // BOOT
  // ═════════════════════════════════════════════════════════════

  Future<void> _checkMasterPassword() async {
    final runId = ++_loadId;
    try {
      final hash = await DatabaseHelper.instance.getMasterPasswordHash();
      final failed = await DatabaseHelper.instance.getMeta('failed_attempts');
      final lockedUntilIso =
      await DatabaseHelper.instance.getMeta('locked_until');

      if (!mounted || _disposed || runId != _loadId) return;

      DateTime? lockedUntil;
      if (lockedUntilIso != null) {
        lockedUntil = DateTime.tryParse(lockedUntilIso);
        if (lockedUntil != null && lockedUntil.isBefore(DateTime.now())) {
          lockedUntil = null;
        }
      }

      setState(() {
        _masterHash = hash;
        _isSetupMode = hash == null;
        _isLoading = false;
        _loadError = null;
        _failedAttempts = int.tryParse(failed ?? '0') ?? 0;
        _lockedUntil = lockedUntil;
      });

      if (_lockedUntil != null) _startLockoutTicker();
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  // ═════════════════════════════════════════════════════════════
  // LOCKOUT TICKER
  // ═════════════════════════════════════════════════════════════

  void _startLockoutTicker() {
    _lockoutTimer?.cancel();
    if (_lockedUntil == null) return;
    _lastRenderedSecond = _remainingSeconds();

    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _disposed) {
        t.cancel();
        return;
      }
      if (_lockedUntil == null || _lockedUntil!.isBefore(DateTime.now())) {
        t.cancel();
        _lastRenderedSecond = -1;
        setState(() {
          _lockedUntil = null;
          _failedAttempts = 0;
        });
        DatabaseHelper.instance.deleteMeta('locked_until');
        DatabaseHelper.instance.deleteMeta('failed_attempts');
      } else {
        final secs = _remainingSeconds();
        if (secs != _lastRenderedSecond) {
          _lastRenderedSecond = secs;
          setState(() {});
        }
      }
    });
  }

  int _remainingSeconds() {
    if (_lockedUntil == null) return 0;
    final diff = _lockedUntil!.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  // ═════════════════════════════════════════════════════════════
  // SETUP MASTER PIN
  //
  // Timing:
  //   Phase 1 (button spinner): BCrypt hash + setMasterPin + DB write
  //   Phase 2 (flip to shell):  _isUnlocked=true, _isDecryptingList=true
  //   Phase 3 (inline shimmer): _loadVault decrypts entries
  // ═════════════════════════════════════════════════════════════

  Future<void> _setupMasterPassword() async {
    if (_masterController.text.length < 4) {
      CustomAlert.show(context,
          message: "Master PIN must be at least 4 characters.",
          type: 'warning');
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    final runId = ++_pinId;
    setState(() => _isUnlocking = true); // ← button spinner ON

    try {
      final pin = _masterController.text;

      // Phase 1: crypto
      final hash = BCrypt.hashpw(pin, BCrypt.gensalt());
      await EncryptionService.setMasterPin(pin);
      await DatabaseHelper.instance.setMasterPassword(hash);

      if (!mounted || _disposed || runId != _pinId) return;

      // Phase 2: flip to vault shell immediately
      setState(() {
        _masterHash = hash;
        _isSetupMode = false;
        _isUnlocked = true;
        _isUnlocking = false;
        _isDecryptingList = true;
        _masterController.clear();
      });

      await _markMigrationDone();

      // Phase 3: decrypt list inline
      await _loadVault();
    } catch (e) {
      if (!mounted || _disposed || runId != _pinId) return;
      EncryptionService.clearSession();
      setState(() {
        _isUnlocking = false;
        _isDecryptingList = false;
      });
      CustomAlert.show(context,
          message: "Could not create vault: $e", type: 'error');
    } finally {
      // Guarantee the button spinner can never get stuck.
      if (mounted && !_disposed && runId == _pinId && _isUnlocking) {
        setState(() => _isUnlocking = false);
      }
    }
  }

  // ═════════════════════════════════════════════════════════════
  // UNLOCK
  //
  // Timing:
  //   Phase 1 (button spinner): checkpw + setMasterPin + migration
  //   Phase 2 (flip to shell):  _isUnlocked=true, _isDecryptingList=true
  //   Phase 3 (inline shimmer): _loadVault decrypts entries
  //   Phase 4 (cleanup):        deleteMeta for failed_attempts / locked_until
  // ═════════════════════════════════════════════════════════════

  Future<void> _unlockVault() async {
    if (_lockedUntil != null && _lockedUntil!.isAfter(DateTime.now())) return;
    if (_masterHash == null) return;

    final ok = BCrypt.checkpw(_masterController.text, _masterHash!);
    if (!ok) {
      await _onFailedAttempt();
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    final runId = ++_pinId;
    setState(() => _isUnlocking = true); // ← button spinner ON

    try {
      final pin = _masterController.text;

      // Phase 1: crypto + migration
      await EncryptionService.setMasterPin(pin);
      if (!mounted || _disposed || runId != _pinId) return;

      await _runMigrationIfNeeded();
      if (!mounted || _disposed || runId != _pinId) return;

      // Phase 2: flip to vault shell immediately
      setState(() {
        _isUnlocked = true;
        _isUnlocking = false;
        _isDecryptingList = true;
        _masterController.clear();
        _failedAttempts = 0;
      });

      // Phase 3: decrypt list inline
      await _loadVault();
      if (!mounted || _disposed || runId != _pinId) return;

      // Phase 4: clear lockout metas
      await DatabaseHelper.instance.deleteMeta('failed_attempts');
      await DatabaseHelper.instance.deleteMeta('locked_until');
    } catch (e) {
      if (!mounted || _disposed || runId != _pinId) return;
      EncryptionService.clearSession();
      setState(() {
        _isUnlocking = false;
        _isDecryptingList = false;
      });
      CustomAlert.show(context,
          message: "Unlock failed: $e", type: 'error');
    } finally {
      if (mounted && !_disposed && runId == _pinId && _isUnlocking) {
        setState(() => _isUnlocking = false);
      }
    }
  }

  Future<void> _onFailedAttempt() async {
    final next = _failedAttempts + 1;

    if (next >= _maxAttempts) {
      final idx = (next - _maxAttempts).clamp(0, _lockoutSeconds.length - 1);
      final lockSeconds = _lockoutSeconds[idx];
      final until = DateTime.now().add(Duration(seconds: lockSeconds));
      await DatabaseHelper.instance
          .setMeta('locked_until', until.toIso8601String());
      await DatabaseHelper.instance
          .setMeta('failed_attempts', next.toString());

      if (!mounted || _disposed) return;
      setState(() {
        _failedAttempts = next;
        _lockedUntil = until;
      });
      _startLockoutTicker();
      CustomAlert.show(context,
          message: "Too many attempts. Try again in ${lockSeconds}s.",
          type: 'error');
      return;
    }

    await DatabaseHelper.instance
        .setMeta('failed_attempts', next.toString());
    if (!mounted || _disposed) return;
    setState(() => _failedAttempts = next);
    CustomAlert.show(context,
        message:
        "Incorrect Master PIN. ${_maxAttempts - next} attempt(s) left.",
        type: 'error');
  }

  // ═════════════════════════════════════════════════════════════
  // CHANGE MASTER PIN
  // ═════════════════════════════════════════════════════════════

  Future<void> _changeMasterPin() async {
    if (_oldMasterController.text.isEmpty ||
        _newMasterController.text.length < 4) {
      CustomAlert.show(context,
          message: "Please enter old PIN and a new PIN (min 4 chars).",
          type: 'warning');
      return;
    }

    if (_masterHash == null ||
        !BCrypt.checkpw(_oldMasterController.text, _masterHash!)) {
      CustomAlert.show(context,
          message: "Incorrect Old Master PIN.", type: 'error');
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    final runId = ++_pinId;
    final oldPin = _oldMasterController.text;
    final newPin = _newMasterController.text;

    setState(() => _isChangingPin = true);

    try {
      // 1. Read rows
      final rows = await DatabaseHelper.instance.getVaultItems();
      if (!mounted || _disposed || runId != _pinId) return;

      // 2. Decrypt everything with OLD pin into memory
      await EncryptionService.setMasterPin(oldPin);

      final staged = <int, Map<String, String>>{};
      for (final row in rows) {
        final id = row['id'] as int;
        final appC = row['appName'] as String;
        final userC = row['username'] as String;
        final passC = row['encryptedPassword'] as String;
        final notesC = (row['notes'] ?? '') as String;

        final app = appC.isEmpty ? '' : await EncryptionService.decrypt(appC);
        final user =
        userC.isEmpty ? '' : await EncryptionService.decrypt(userC);
        final pass =
        passC.isEmpty ? '' : await EncryptionService.decrypt(passC);
        final notes =
        notesC.isEmpty ? '' : await EncryptionService.decrypt(notesC);

        if (app.startsWith("⚠️") ||
            user.startsWith("⚠️") ||
            pass.startsWith("⚠️") ||
            notes.startsWith("⚠️")) {
          throw Exception(
              "Cannot decrypt entry #$id with the old PIN. Aborting — no data was changed.");
        }
        if (!mounted || _disposed || runId != _pinId) return;
        staged[id] = {
          'app': app,
          'user': user,
          'pass': pass,
          'notes': notes,
        };
      }

      // 3. Switch to NEW pin and re-encrypt
      await EncryptionService.setMasterPin(newPin);

      final written = <int, Map<String, String>>{};
      for (final entry in staged.entries) {
        final id = entry.key;
        final v = entry.value;
        written[id] = {
          'appName': await EncryptionService.encrypt(v['app']!),
          'username': await EncryptionService.encrypt(v['user']!),
          'encryptedPassword': await EncryptionService.encrypt(v['pass']!),
          'notes': await EncryptionService.encrypt(v['notes']!),
        };
        if (!mounted || _disposed || runId != _pinId) return;
      }

      // 4. Persist all rows
      for (final entry in written.entries) {
        final id = entry.key;
        final v = entry.value;
        await DatabaseHelper.instance.updateVaultEncryptedFields(
          id,
          appName: v['appName']!,
          username: v['username']!,
          encryptedPassword: v['encryptedPassword']!,
          notes: v['notes']!,
        );
        if (!mounted || _disposed || runId != _pinId) return;
      }

      // 5. Update hash
      final newHash = BCrypt.hashpw(newPin, BCrypt.gensalt());
      await DatabaseHelper.instance.setMasterPassword(newHash);
      if (!mounted || _disposed || runId != _pinId) return;

      setState(() {
        _masterHash = newHash;
        _isChangingPin = false;
        _isDecryptingList = true;
        _oldMasterController.clear();
        _newMasterController.clear();
      });

      await _loadVault();
      if (!mounted || _disposed || runId != _pinId) return;
      CustomAlert.show(context,
          message: "Master PIN Updated Successfully!", type: 'success');
    } catch (e) {
      if (!mounted || _disposed || runId != _pinId) return;
      EncryptionService.clearSession();
      CustomAlert.show(context,
          message: "Change PIN failed (no data changed): $e",
          type: 'error');
    } finally {
      if (mounted && !_disposed && runId == _pinId && _isChangingPin) {
        setState(() => _isChangingPin = false);
      }
    }
  }

  // ═════════════════════════════════════════════════════════════
  // MIGRATION
  // ═════════════════════════════════════════════════════════════

  Future<void> _markMigrationDone() async {
    await DatabaseHelper.instance.setMeta(_migrationFlagKey, '1');
  }

  Future<void> _runMigrationIfNeeded() async {
    final done = await DatabaseHelper.instance.getMeta(_migrationFlagKey);
    if (done == '1') return;

    final legacyExists = await EncryptionService.hasLegacyKey();
    if (!legacyExists) {
      await _markMigrationDone();
      return;
    }

    final rows = await DatabaseHelper.instance.getVaultItems();
    for (final row in rows) {
      final id = row['id'] as int;
      final app = row['appName'] as String;
      final user = row['username'] as String;
      final pass = row['encryptedPassword'] as String;
      final notes = (row['notes'] ?? '') as String;

      final newApp = (await EncryptionService.migrateOne(app)) ?? app;
      final newUser = (await EncryptionService.migrateOne(user)) ?? user;
      final newPass = (await EncryptionService.migrateOne(pass)) ?? pass;
      final newNotes = (await EncryptionService.migrateOne(notes)) ?? notes;

      if (newApp != app ||
          newUser != user ||
          newPass != pass ||
          newNotes != notes) {
        await DatabaseHelper.instance.updateVaultEncryptedFields(
          id,
          appName: newApp,
          username: newUser,
          encryptedPassword: newPass,
          notes: newNotes,
        );
      }
    }

    await EncryptionService.purgeLegacyKey();
    await _markMigrationDone();
  }

  // ═════════════════════════════════════════════════════════════
  // LOAD VAULT LIST
  // ─────────────────────────────────────────────────────────────
  // Always clears _isDecryptingList — on success AND on error.
  // ═════════════════════════════════════════════════════════════

  Future<void> _loadVault() async {
    final runId = ++_loadId;
    try {
      final items = await DatabaseHelper.instance.getVaultItems();
      if (!mounted || _disposed || runId != _loadId) return;

      final temp = <int, String>{};
      for (final item in items) {
        final id = item['id'] as int;
        temp[id] =
        await EncryptionService.decrypt(item['appName'] as String);
        if (!mounted || _disposed || runId != _loadId) return;
      }

      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _decryptedAppNames
          ..clear()
          ..addAll(temp);
        _vaultItems = items;
        _isDecryptingList = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _loadError = e.toString();
        _isDecryptingList = false;
      });
    }
  }

  // ═════════════════════════════════════════════════════════════
  // SAVE ITEM
  // ═════════════════════════════════════════════════════════════

  Future<void> _saveItem() async {
    if (_appController.text.isEmpty ||
        _userController.text.isEmpty ||
        _passController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Please fill in all fields.", type: 'warning');
      return;
    }

    if (_isSaving) return;
    _isSaving = true;

    final appText = _appController.text.trim();
    final userText = _userController.text.trim();
    final passText = _passController.text;
    final notesText = _notesController.text.trim();

    FocusManager.instance.primaryFocus?.unfocus();
    final runId = ++_saveId;

    try {
      final encApp = await EncryptionService.encrypt(appText);
      if (!mounted || _disposed || runId != _saveId) return;
      final encUser = await EncryptionService.encrypt(userText);
      if (!mounted || _disposed || runId != _saveId) return;
      final encPass = await EncryptionService.encrypt(passText);
      if (!mounted || _disposed || runId != _saveId) return;
      final encNotes = await EncryptionService.encrypt(notesText);
      if (!mounted || _disposed || runId != _saveId) return;

      await DatabaseHelper.instance.insertVaultItem({
        'appName': encApp,
        'username': encUser,
        'encryptedPassword': encPass,
        'notes': encNotes,
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (!mounted || _disposed || runId != _saveId) return;

      _appController.clear();
      _userController.clear();
      _passController.clear();
      _notesController.clear();

      setState(() {
        _isAdding = false;
        _isDecryptingList = true;
      });

      await _loadVault();
      if (!mounted || _disposed || runId != _saveId) return;

      CustomAlert.show(context,
          message: "Password Encrypted & Saved!", type: 'success');
    } catch (e) {
      if (!mounted || _disposed || runId != _saveId) return;
      CustomAlert.show(context,
          message: "Failed to save: $e", type: 'error');
    } finally {
      _isSaving = false;
    }
  }

  // ═════════════════════════════════════════════════════════════
  // ITEM ACTIONS
  // ═════════════════════════════════════════════════════════════

  Future<void> _copyPassword(String encryptedPass) async {
    try {
      final decrypted = await EncryptionService.decrypt(encryptedPass);
      if (!mounted || _disposed) return;

      if (decrypted.startsWith("⚠️") || decrypted.isEmpty) {
        CustomAlert.show(context,
            message:
            "Failed to decrypt. This entry may be from an older app version.",
            type: 'error');
        return;
      }

      await Clipboard.setData(ClipboardData(text: decrypted));
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Password copied! Go to app and paste.", type: 'success');
    } catch (e) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Copy failed: $e", type: 'error');
    }
  }

  Future<void> _deleteItem(int id) async {
    try {
      await DatabaseHelper.instance.deleteVaultItem(id);
      if (!mounted || _disposed) return;
      _decryptedAppNames.remove(id);
      setState(() => _isDecryptingList = true);
      await _loadVault();
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() => _isDecryptingList = false);
      CustomAlert.show(context,
          message: "Delete failed: $e", type: 'error');
    }
  }

  Future<void> _showItemDetails(Map<String, dynamic> item) async {
    try {
      final app = await EncryptionService.decrypt(item['appName'] as String);
      if (!mounted || _disposed) return;
      final user =
      await EncryptionService.decrypt(item['username'] as String);
      if (!mounted || _disposed) return;
      final pass =
      await EncryptionService.decrypt(item['encryptedPassword'] as String);
      if (!mounted || _disposed) return;
      final notes =
      await EncryptionService.decrypt((item['notes'] ?? '') as String);
      if (!mounted || _disposed) return;

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: SecureSphereColors.prussianBlue,
          title: Text(
            app,
            style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.white,
                fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("User: $user",
                  style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate)),
              const SizedBox(height: 8),
              SelectableText("Pass: $pass",
                  style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.laserGreen,
                      fontSize: 16)),
              if (notes.isNotEmpty && !notes.startsWith("⚠️")) ...[
                const SizedBox(height: 16),
                const Text("Notes:",
                    style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate,
                        fontSize: 12)),
                Text(notes,
                    style: const TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.white)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CLOSE',
                  style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Could not open item: $e", type: 'error');
    }
  }

  // ═════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════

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
      return const CustomLoader(
          key: ValueKey('vault-loader'), state: LoaderState.loading);
    }

    if (_loadError != null) {
      return CustomLoader(
        key: const ValueKey('vault-error'),
        state: LoaderState.error,
        errorMessage: _loadError,
        onRetry: () {
          setState(() {
            _isLoading = true;
            _loadError = null;
          });
          _checkMasterPassword();
        },
      );
    }

    if (_isSetupMode) {
      return _buildAuthScreen(
        key: const ValueKey('vault-setup'),
        title: "CREATE MASTER PIN",
        subtitle: "Set a secure PIN to protect your vault.",
        buttonText: 'CREATE VAULT',
        onPressed: _isUnlocking ? () {} : _setupMasterPassword,
        controller: _masterController,
        showSpinner: _isUnlocking,
      );
    }

    if (!_isUnlocked) {
      final locked =
          _lockedUntil != null && _lockedUntil!.isAfter(DateTime.now());
      return _buildAuthScreen(
        key: const ValueKey('vault-locked'),
        title: "VAULT LOCKED",
        subtitle: locked
            ? "Too many attempts. Try again in ${_remainingSeconds()}s."
            : "Enter your Master PIN to unlock.",
        buttonText: 'UNLOCK',
        onPressed: locked || _isUnlocking ? () {} : _unlockVault,
        controller: _masterController,
        showSpinner: _isUnlocking,
      );
    }

    if (_isChangingPin) return _buildChangePinScreen();
    return _buildVaultContent();
  }

  Widget _buildChangePinScreen() {
    return Scaffold(
      key: const ValueKey('vault-change-pin'),
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('CHANGE MASTER PIN',
            style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 16,
                color: SecureSphereColors.white)),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            _buildLabel('OLD MASTER PIN'),
            _buildTextField(_oldMasterController, 'Enter old PIN',
                isPassword: true),
            const SizedBox(height: 24),
            _buildLabel('NEW MASTER PIN'),
            _buildTextField(
                _newMasterController, 'Enter new PIN (min 4 chars)',
                isPassword: true),
            const SizedBox(height: 40),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isChangingPin
                        ? null
                        : () => setState(() => _isChangingPin = false),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                            color: SecureSphereColors.paleSlate)),
                    child: const Text('CANCEL',
                        style: TextStyle(
                            fontFamily: 'Orbitron',
                            color: SecureSphereColors.paleSlate)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isChangingPin ? null : _changeMasterPin,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: SecureSphereColors.pacificBlue),
                    child: Text(
                        _isChangingPin ? 'UPDATING...' : 'UPDATE PIN',
                        style: const TextStyle(
                            fontFamily: 'Orbitron',
                            color: SecureSphereColors.inkBlack,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVaultContent() {
    return Scaffold(
      key: const ValueKey('vault-unlocked'),
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('SECURE VAULT',
            style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 16,
                color: SecureSphereColors.white)),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings,
                color: SecureSphereColors.paleSlate),
            onPressed: _isDecryptingList
                ? null
                : () => setState(() => _isChangingPin = true),
          ),
          IconButton(
            icon: const Icon(Icons.lock, color: SecureSphereColors.alertRed),
            onPressed: () {
              EncryptionService.clearSession();
              setState(() {
                _isUnlocked = false;
                _vaultItems = [];
                _decryptedAppNames.clear();
                _isDecryptingList = false;
              });
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_isAdding)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => setState(() => _isAdding = true),
                  icon: const Icon(Icons.add,
                      color: SecureSphereColors.inkBlack),
                  label: const Text('ADD NEW PASSWORD',
                      style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.inkBlack,
                          fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: SecureSphereColors.pacificBlue),
                ),
              ),

            if (_isAdding) ...[
              _buildLabel('APP / WEBSITE'),
              _buildTextField(_appController, 'e.g., Netflix'),
              const SizedBox(height: 16),
              _buildLabel('USERNAME / EMAIL'),
              _buildTextField(_userController, 'e.g., user@email.com'),
              const SizedBox(height: 16),
              _buildLabel('PASSWORD'),
              _buildTextField(_passController, 'Enter password',
                  isPassword: true),
              const SizedBox(height: 16),
              _buildLabel('NOTES (OPTIONAL)'),
              _buildTextField(_notesController, 'e.g., Recovery pin 1234'),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          setState(() => _isAdding = false),
                      child: const Text('CANCEL',
                          style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.paleSlate)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveItem,
                      style: ElevatedButton.styleFrom(
                          backgroundColor: SecureSphereColors.laserGreen),
                      child: Text(
                          _isSaving ? 'SAVING...' : 'SAVE',
                          style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.inkBlack,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 40),
            _buildLabel('SAVED PASSWORDS'),
            const SizedBox(height: 16),

            if (_isDecryptingList)
              _buildInlineShimmer()
            else if (_vaultItems.isEmpty)
              const Center(
                child: Text('No passwords saved yet.',
                    style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate)),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _vaultItems.length,
                itemBuilder: (context, index) {
                  final item = _vaultItems[index];
                  final itemId = item['id'] as int;
                  final displayName =
                      _decryptedAppNames[itemId] ?? "Decrypting...";
                  final isBroken = displayName.startsWith("⚠️");

                  return InkWell(
                    onTap: () => _showItemDetails(item),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: SecureSphereColors.prussianBlue
                            .withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: isBroken
                                ? Colors.redAccent.withValues(alpha: 0.3)
                                : SecureSphereColors.paleSlate
                                .withValues(alpha: 0.1)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                if (isBroken)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 6),
                                    child: Icon(
                                        Icons.warning_amber_rounded,
                                        color: Colors.redAccent,
                                        size: 16),
                                  ),
                                Expanded(
                                  child: Text(
                                    isBroken ? "Corrupted Entry" : displayName,
                                    style: TextStyle(
                                        fontFamily: 'Orbitron',
                                        color: isBroken
                                            ? Colors.redAccent
                                            : SecureSphereColors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: isBroken
                                    ? null
                                    : () => _copyPassword(
                                    item['encryptedPassword'] as String),
                                icon: const Icon(Icons.copy,
                                    color: SecureSphereColors.pacificBlue,
                                    size: 16),
                                label: const Text("COPY",
                                    style: TextStyle(
                                        fontFamily: 'Orbitron',
                                        color:
                                        SecureSphereColors.pacificBlue,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete,
                                    color: SecureSphereColors.alertRed,
                                    size: 20),
                                onPressed: () => _deleteItem(itemId),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineShimmer() {
    return Column(
      children: List.generate(
        3,
            (_) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 64,
          decoration: BoxDecoration(
            color: SecureSphereColors.prussianBlue.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthScreen({
    required Key key,
    required String title,
    required String subtitle,
    required String buttonText,
    required VoidCallback onPressed,
    required TextEditingController controller,
    bool showSpinner = false,
  }) {
    return Scaffold(
      key: key,
      backgroundColor: SecureSphereColors.inkBlack,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock,
                  color: SecureSphereColors.pacificBlue, size: 80),
              const SizedBox(height: 24),
              Text(title,
                  style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 14)),
              const SizedBox(height: 32),
              SizedBox(
                width: 200,
                child: TextField(
                  controller: controller,
                  obscureText: true,
                  textAlign: TextAlign.center,
                  enabled: !showSpinner,
                  style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontSize: 24,
                      letterSpacing: 8.0),
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    counterText: "",
                    enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.grey)),
                    focusedBorder: OutlineInputBorder(
                        borderSide: BorderSide(
                            color: SecureSphereColors.pacificBlue)),
                  ),
                  onSubmitted: (_) => onPressed(),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 200,
                height: 50,
                child: ElevatedButton(
                  onPressed: onPressed,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: SecureSphereColors.pacificBlue),
                  child: showSpinner
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SecureSphereColors.inkBlack),
                  )
                      : Text(buttonText,
                      style: const TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.inkBlack,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) => Text(
    text,
    style: const TextStyle(
        fontFamily: 'Orbitron',
        color: SecureSphereColors.paleSlate,
        fontSize: 12,
        fontWeight: FontWeight.bold),
  );

  Widget _buildTextField(TextEditingController controller, String hint,
      {bool isPassword = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: controller,
        obscureText: isPassword,
        style: const TextStyle(
            fontFamily: 'Orbitron', color: SecureSphereColors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
              fontSize: 14),
          filled: true,
          fillColor:
          SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                  color: SecureSphereColors.pacificBlue, width: 1.5)),
        ),
      ),
    );
  }
}