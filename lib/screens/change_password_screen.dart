import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../repository/user.dart';
import '../widgets/custom_alert.dart';
import '../services/breach_check_service.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _userRepository = UserRepository();
  final _breachService = BreachCheckService();

  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _newPasswordFocus = FocusNode();

  bool _isSaving = false;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  // Live password strength flags (updated on every keystroke — local only)
  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;

  // Breach state
  bool _isCheckingBreach = false;
  bool? _isPasswordBreached;

  // Cache: password -> breached?
  final Map<String, bool> _breachCache = {};

  // The last password value we ran / are running a breach check for.
  String _lastCheckedPassword = '';

  // Guard against stale results when the value changes mid-flight.
  int _breachRequestId = 0;

  @override
  void initState() {
    super.initState();

    // Live strength flags only — no breach call on keystroke.
    _newPasswordController.addListener(_updateStrengthFlags);

    // Trigger breach check when the field loses focus.
    _newPasswordFocus.addListener(_handleNewPasswordFocus);
  }

  @override
  void dispose() {
    _breachRequestId++;
    _newPasswordController.removeListener(_updateStrengthFlags);
    _newPasswordFocus.removeListener(_handleNewPasswordFocus);
    _newPasswordFocus.dispose();
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleNewPasswordFocus() {
    if (_newPasswordFocus.hasFocus) {
      // Gained focus — do nothing here (no API call on focus-in).
      return;
    }
    // Lost focus — this is when we validate the breach status.
    _runBreachCheck();
  }

  /// Updates the 5 boolean strength flags. Called on every keystroke.
  /// Does NOT hit the network.
  void _updateStrengthFlags() {
    final p = _newPasswordController.text;
    setState(() {
      _hasMinLength = p.length >= 8;
      _hasUppercase = p.contains(RegExp(r'[A-Z]'));
      _hasLowercase = p.contains(RegExp(r'[a-z]'));
      _hasNumber = p.contains(RegExp(r'[0-9]'));
      _hasSpecialChar =
          p.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\\[\]`~;]'));
    });
  }

  /// Runs the breach check for the current password **only if needed**.
  /// Safe to call multiple times — returns immediately when:
  ///   - password is empty / not strong,
  ///   - value is unchanged since last check,
  ///   - cached result already exists,
  ///   - widget disposed,
  ///   - a check is already in flight for the same value.
  Future<void> _runBreachCheck({bool force = false}) async {
    if (!mounted) return;

    final p = _newPasswordController.text;

    if (p.isEmpty || !_isPasswordStrong) {
      if (_isPasswordBreached != null) {
        setState(() => _isPasswordBreached = null);
      }
      _lastCheckedPassword = '';
      return;
    }

    // Already checked this exact password — reuse, no network.
    if (!force && p == _lastCheckedPassword) return;

    // Cached result for this exact password — apply instantly.
    if (_breachCache.containsKey(p)) {
      setState(() {
        _isPasswordBreached = _breachCache[p];
        _isCheckingBreach = false;
      });
      _lastCheckedPassword = p;
      return;
    }

    // Don't double-fire if a check is already running for the same value.
    if (_isCheckingBreach && _lastCheckedPassword == p) return;

    final runId = ++_breachRequestId;
    _lastCheckedPassword = p;

    setState(() {
      _isCheckingBreach = true;
      _isPasswordBreached = null;
    });

    try {
      final breached = await _breachService.isPasswordBreached(p);

      // Drop stale results (value changed, screen closed, newer check started).
      if (!mounted || runId != _breachRequestId) return;
      if (_newPasswordController.text != p) return;

      _breachCache[p] = breached;
      setState(() {
        _isPasswordBreached = breached;
        _isCheckingBreach = false;
      });
    } catch (_) {
      if (!mounted || runId != _breachRequestId) return;
      if (_newPasswordController.text != p) return;
      // Don't cache failures; allow a retry on next blur.
      setState(() {
        _isPasswordBreached = null;
        _isCheckingBreach = false;
      });
    }
  }

  bool get _isPasswordStrong =>
      _hasMinLength &&
          _hasUppercase &&
          _hasLowercase &&
          _hasNumber &&
          _hasSpecialChar;

  bool get _passwordsMatch =>
      _newPasswordController.text == _confirmPasswordController.text &&
          _confirmPasswordController.text.isNotEmpty;

  bool get _canSubmit =>
      _isPasswordStrong &&
          _passwordsMatch &&
          _isPasswordBreached == false &&
          !_isCheckingBreach &&
          !_isSaving;

  Future<void> _changePassword() async {
    final oldPwd = _oldPasswordController.text;
    final newPwd = _newPasswordController.text;
    final confirmPwd = _confirmPasswordController.text;

    if (oldPwd.isEmpty || newPwd.isEmpty || confirmPwd.isEmpty) {
      CustomAlert.show(context,
          message: "Please fill all fields.", type: 'warning');
      return;
    }
    if (!_isPasswordStrong) {
      CustomAlert.show(context,
          message: "New password does not meet all requirements.",
          type: 'warning');
      return;
    }
    if (oldPwd == newPwd) {
      CustomAlert.show(context,
          message: "New password must be different from the old password.",
          type: 'warning');
      return;
    }
    if (newPwd != confirmPwd) {
      CustomAlert.show(context,
          message: "New passwords do not match.", type: 'error');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final isOldCorrect = await _userRepository.verifyPassword(oldPwd);
      if (!mounted) return;
      if (!isOldCorrect) {
        setState(() => _isSaving = false);
        CustomAlert.show(context,
            message: "Current password is incorrect.", type: 'error');
        return;
      }

      // Final breach check — only if not already known-safe for this value.
      if (!(_lastCheckedPassword == newPwd &&
          _isPasswordBreached == false)) {
        final breached = _breachCache.containsKey(newPwd)
            ? _breachCache[newPwd]!
            : await _breachService.isPasswordBreached(newPwd);

        if (!mounted) return;
        _breachCache[newPwd] = breached;
        _lastCheckedPassword = newPwd;

        if (breached) {
          setState(() {
            _isPasswordBreached = true;
            _isSaving = false;
          });
          CustomAlert.show(
            context,
            message:
            "This new password has been exposed in a data breach. Choose a safer one.",
            type: 'error',
          );
          return;
        }
        setState(() => _isPasswordBreached = false);
      }

      await _userRepository.updatePassword(newPwd);
      if (!mounted) return;

      setState(() => _isSaving = false);
      CustomAlert.show(context,
          message: "Password changed successfully!", type: 'success');
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint("Change password error: $e");
      if (!mounted) return;
      setState(() => _isSaving = false);
      CustomAlert.show(context,
          message: "Failed to change password. Try again.", type: 'error');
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
          'CHANGE PASSWORD',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: SecureSphereColors.pacificBlue.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_reset,
                  color: SecureSphereColors.pacificBlue,
                  size: 40,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Center(
              child: Text(
                "Create a new password",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                "Your new password must be secure.",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 32),

            _buildFieldLabel('CURRENT PASSWORD'),
            _buildTextField(
              controller: _oldPasswordController,
              hint: 'Enter your current password',
              obscure: _obscureOld,
              icon: Icons.lock_outline,
              onToggle: () => setState(() => _obscureOld = !_obscureOld),
            ),
            const SizedBox(height: 24),

            _buildFieldLabel('NEW PASSWORD'),
            _buildTextField(
              controller: _newPasswordController,
              hint: 'Enter new password',
              obscure: _obscureNew,
              icon: Icons.lock,
              focusNode: _newPasswordFocus,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
            ),
            const SizedBox(height: 12),

            _buildStrengthChecklist(),
            const SizedBox(height: 10),
            _buildBreachStatus(),
            const SizedBox(height: 24),

            _buildFieldLabel('CONFIRM NEW PASSWORD'),
            _buildTextField(
              controller: _confirmPasswordController,
              hint: 'Re-enter new password',
              obscure: _obscureConfirm,
              icon: Icons.lock_outline,
              onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),

            if (_confirmPasswordController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Row(
                  children: [
                    Icon(
                      _passwordsMatch ? Icons.check_circle : Icons.cancel,
                      size: 16,
                      color: _passwordsMatch
                          ? Colors.greenAccent
                          : Colors.redAccent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _passwordsMatch
                          ? "Passwords match"
                          : "Passwords do not match",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: _passwordsMatch
                            ? Colors.greenAccent
                            : Colors.redAccent,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: _canSubmit ? _changePassword : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _canSubmit
                      ? SecureSphereColors.pacificBlue
                      : SecureSphereColors.paleSlate.withValues(alpha: 0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _isSaving ? 'UPDATING…' : 'UPDATE PASSWORD',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: _canSubmit ? Colors.black : Colors.white54,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildBreachStatus() {
    if (_isCheckingBreach) {
      return const Row(
        children: [
          Icon(Icons.hourglass_top, size: 16, color: Colors.amber),
          SizedBox(width: 8),
          Text(
            "Checking breach database...",
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.amber,
              fontSize: 12,
            ),
          ),
        ],
      );
    }
    if (_isPasswordBreached == true) {
      return const Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: Colors.redAccent),
          SizedBox(width: 6),
          Expanded(
            child: Text(
              "This password appears in a data breach. Choose another.",
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: Colors.redAccent,
                fontSize: 12,
              ),
            ),
          ),
        ],
      );
    }
    if (_isPasswordBreached == false) {
      return const Row(
        children: [
          Icon(Icons.verified_user, size: 16, color: Colors.greenAccent),
          SizedBox(width: 6),
          Text(
            "Password is safe (not in known breaches)",
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.greenAccent,
              fontSize: 12,
            ),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildFieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required bool obscure,
    required IconData icon,
    required VoidCallback onToggle,
    FocusNode? focusNode,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      obscureText: obscure,
      style: const TextStyle(
        fontFamily: 'Orbitron',
        color: Colors.white,
      ),
      // Confirm field keystrokes still re-render the match indicator.
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
          fontSize: 14,
        ),
        prefixIcon: Icon(
          icon,
          color: SecureSphereColors.paleSlate,
          size: 20,
        ),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off : Icons.visibility,
            color: SecureSphereColors.paleSlate,
            size: 20,
          ),
          onPressed: onToggle,
        ),
        filled: true,
        fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
    );
  }

  Widget _buildStrengthChecklist() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Password must contain:",
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          _buildCheckRow("At least 8 characters", _hasMinLength),
          _buildCheckRow("One uppercase letter (A-Z)", _hasUppercase),
          _buildCheckRow("One lowercase letter (a-z)", _hasLowercase),
          _buildCheckRow("One number (0-9)", _hasNumber),
          _buildCheckRow("One special character (!@#\$%^&*)", _hasSpecialChar),
        ],
      ),
    );
  }

  Widget _buildCheckRow(String text, bool passed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        children: [
          Icon(
            passed ? Icons.check_circle : Icons.radio_button_unchecked,
            color: passed ? Colors.greenAccent : Colors.grey,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: passed
                  ? Colors.greenAccent
                  : SecureSphereColors.paleSlate,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}