import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/custom_colors.dart';
import '../repository/user.dart';
import '../widgets/custom_alert.dart';
import '../widgets/smooth_page_route.dart';
import '../services/otp_service.dart';
import '../services/breach_check_service.dart';
import 'login_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final List<TextEditingController> _otpControllers =
  List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes =
  List.generate(6, (_) => FocusNode());

  final _newPasswordFocus = FocusNode();

  final _otpService = OtpService();
  final _userRepository = UserRepository();
  final _breachService = BreachCheckService();

  int _step = 1;
  bool _isLoading = false;
  int _secondsRemaining = 900;
  Timer? _timer;

  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;

  // Breach state — same pattern as change_password_screen.
  bool _isCheckingBreach = false;
  bool? _isPasswordBreached;
  final Map<String, bool> _breachCache = {};
  String _lastCheckedPassword = '';
  int _breachRequestId = 0;

  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  int _requestId = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _newPasswordController.addListener(_updateStrengthFlags);
    _newPasswordFocus.addListener(_onNewPasswordFocus);
  }

  void _onNewPasswordFocus() {
    if (_newPasswordFocus.hasFocus) return;
    // Blur — safe to run the breach API once.
    _runBreachCheck();
  }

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

  Future<void> _runBreachCheck({bool force = false}) async {
    if (!mounted || _disposed) return;

    final p = _newPasswordController.text;

    if (p.isEmpty || !_isPasswordStrong) {
      if (_isPasswordBreached != null) {
        setState(() => _isPasswordBreached = null);
      }
      _lastCheckedPassword = '';
      return;
    }

    if (!force && p == _lastCheckedPassword) return;

    if (_breachCache.containsKey(p)) {
      setState(() {
        _isPasswordBreached = _breachCache[p];
        _isCheckingBreach = false;
      });
      _lastCheckedPassword = p;
      return;
    }

    if (_isCheckingBreach && _lastCheckedPassword == p) return;

    final runId = ++_breachRequestId;
    _lastCheckedPassword = p;

    setState(() {
      _isCheckingBreach = true;
      _isPasswordBreached = null;
    });

    try {
      final breached = await _breachService.isPasswordBreached(p);
      if (!mounted || _disposed || runId != _breachRequestId) return;
      if (_newPasswordController.text != p) return;

      _breachCache[p] = breached;
      setState(() {
        _isPasswordBreached = breached;
        _isCheckingBreach = false;
      });
    } catch (_) {
      if (!mounted || _disposed || runId != _breachRequestId) return;
      if (_newPasswordController.text != p) return;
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
          !_isCheckingBreach;

  String get _otpValue => _otpControllers.map((c) => c.text).join();

  void _startTimer() {
    _timer?.cancel();
    if (!mounted || _disposed) return;
    _secondsRemaining = 900;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _disposed) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _handleSendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter your email.", type: 'warning');
      return;
    }
    final runId = ++_requestId;
    setState(() => _isLoading = true);
    final success = await _otpService.generateOtp(
      email,
      purpose: 'reset_password',
    );
    if (!mounted || _disposed || runId != _requestId) return;
    setState(() => _isLoading = false);
    if (success) {
      setState(() => _step = 2);
      _startTimer();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_disposed) _otpFocusNodes[0].requestFocus();
      });
      CustomAlert.show(context,
          message: "OTP sent to $email", type: 'success');
    } else {
      CustomAlert.show(context,
          message: "Failed to send OTP. Check email.", type: 'error');
    }
  }

  Future<void> _handleResendOtp() async {
    final email = _emailController.text.trim();
    final runId = ++_requestId;
    setState(() => _isLoading = true);
    final success = await _otpService.generateOtp(
      email,
      purpose: 'reset_password',
    );
    if (!mounted || _disposed || runId != _requestId) return;
    setState(() => _isLoading = false);
    if (success) {
      _startTimer();
      for (var c in _otpControllers) {
        c.clear();
      }
      if (mounted && !_disposed) _otpFocusNodes[0].requestFocus();
      CustomAlert.show(context,
          message: "New OTP sent to $email", type: 'success');
    } else {
      CustomAlert.show(context,
          message: "Failed to resend OTP.", type: 'error');
    }
  }

  Future<void> _handleResetPassword() async {
    final email = _emailController.text.trim();
    final otp = _otpValue;
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (otp.length != 6) {
      CustomAlert.show(context,
          message: "Please enter all 6 OTP digits.", type: 'warning');
      return;
    }
    if (!_isPasswordStrong) {
      CustomAlert.show(context,
          message: "Password does not meet all requirements.",
          type: 'warning');
      return;
    }
    if (newPassword != confirmPassword) {
      CustomAlert.show(context,
          message: "Passwords do not match.", type: 'error');
      return;
    }
    if (_secondsRemaining <= 0) {
      CustomAlert.show(context,
          message: "OTP expired. Please request a new one.", type: 'warning');
      return;
    }

    final runId = ++_requestId;
    setState(() => _isLoading = true);

    try {
      // Final breach check — reuse cache / known-safe value.
      if (!(_lastCheckedPassword == newPassword &&
          _isPasswordBreached == false)) {
        final breached = _breachCache.containsKey(newPassword)
            ? _breachCache[newPassword]!
            : await _breachService.isPasswordBreached(newPassword);

        if (!mounted || _disposed || runId != _requestId) return;

        _breachCache[newPassword] = breached;
        _lastCheckedPassword = newPassword;

        if (breached) {
          setState(() {
            _isPasswordBreached = true;
            _isLoading = false;
          });
          CustomAlert.show(
            context,
            message:
            "This password has been exposed in a data breach. Choose a safer one.",
            type: 'error',
          );
          return;
        }
        setState(() => _isPasswordBreached = false);
      }

      final isCorrect = await _otpService.verifyOtp(
        email,
        otp,
        purpose: 'reset_password',
      );

      if (!mounted || _disposed || runId != _requestId) return;

      if (isCorrect) {
        await _userRepository.updatePassword(newPassword);
        if (!mounted || _disposed || runId != _requestId) return;

        setState(() => _isLoading = false);
        CustomAlert.show(context,
            message: "Password Reset Successful!", type: 'success');
        Navigator.of(context).pushReplacement(
          SmoothPageRoute(builder: (context) => const LoginScreen()),
        );
      } else {
        setState(() => _isLoading = false);
        CustomAlert.show(context,
            message: "Invalid or expired OTP.", type: 'error');
        for (var c in _otpControllers) {
          c.clear();
        }
        if (mounted && !_disposed) _otpFocusNodes[0].requestFocus();
      }
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "Failed to update local password.", type: 'error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _breachRequestId++;
    _timer?.cancel();
    _newPasswordController.removeListener(_updateStrengthFlags);
    _newPasswordFocus.removeListener(_onNewPasswordFocus);
    _newPasswordFocus.dispose();
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    for (var c in _otpControllers) {
      c.dispose();
    }
    for (var f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
          const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lock_reset,
                color: SecureSphereColors.pacificBlue,
                size: 48,
              ),
              const SizedBox(height: 32),
              Text(
                _step == 1 ? 'FORGOT PASSWORD' : 'RESET PASSWORD',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _step == 1
                    ? 'Enter your email to receive a reset code.'
                    : 'Enter the code sent to ${_emailController.text} and your new password.',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 40),

              if (_step == 1) ...[
                _buildTextField(
                  label: 'EMAIL',
                  hint: 'Enter your email',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 32),
                _buildButton(text: 'SEND OTP', onPressed: _handleSendOtp),
              ] else ...[
                const Text(
                  'OTP CODE',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: List.generate(6, (index) {
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: index == 5 ? 0 : 8),
                        child: AspectRatio(
                          aspectRatio: 0.85,
                          child: TextField(
                            controller: _otpControllers[index],
                            focusNode: _otpFocusNodes[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 1,
                            style: const TextStyle(
                              fontFamily: 'Orbitron',
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              counterText: "",
                              filled: true,
                              fillColor: SecureSphereColors.prussianBlue
                                  .withValues(alpha: 0.5),
                              contentPadding: EdgeInsets.zero,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: SecureSphereColors.pacificBlue,
                                  width: 2,
                                ),
                              ),
                            ),
                            onChanged: (value) {
                              if (value.isNotEmpty) {
                                if (index < 5) {
                                  _otpFocusNodes[index + 1].requestFocus();
                                } else {
                                  _otpFocusNodes[index].unfocus();
                                }
                              } else if (value.isEmpty && index > 0) {
                                _otpFocusNodes[index - 1].requestFocus();
                              }
                            },
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _secondsRemaining > 0
                          ? 'Expires in ${(_secondsRemaining ~/ 60).toString().padLeft(2, '0')}:${(_secondsRemaining % 60).toString().padLeft(2, '0')}'
                          : 'Code Expired',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: _secondsRemaining > 0
                            ? SecureSphereColors.paleSlate
                            : SecureSphereColors.alertRed,
                        fontSize: 12,
                      ),
                    ),
                    TextButton(
                      onPressed: _isLoading ? null : _handleResendOtp,
                      child: const Text(
                        'RESEND OTP',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.pacificBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                _buildTextField(
                  label: 'NEW PASSWORD',
                  hint: 'Enter new password',
                  controller: _newPasswordController,
                  isPassword: true,
                  obscureText: _obscureNewPassword,
                  onToggleVisibility: () => setState(
                          () => _obscureNewPassword = !_obscureNewPassword),
                  focusNode: _newPasswordFocus,
                ),
                const SizedBox(height: 12),
                _buildStrengthChecklist(),
                const SizedBox(height: 10),
                _buildBreachStatus(),
                const SizedBox(height: 20),
                _buildTextField(
                  label: 'CONFIRM PASSWORD',
                  hint: 'Re-enter new password',
                  controller: _confirmPasswordController,
                  isPassword: true,
                  obscureText: _obscureConfirmPassword,
                  onToggleVisibility: () => setState(
                          () => _obscureConfirmPassword = !_obscureConfirmPassword),
                ),
                if (_confirmPasswordController.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Row(
                      children: [
                        Icon(
                          _passwordsMatch
                              ? Icons.check_circle
                              : Icons.cancel,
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
                const SizedBox(height: 32),
                _buildButton(
                  text: 'RESET PASSWORD',
                  onPressed: _handleResetPassword,
                  enabled: _canSubmit,
                ),
              ],
            ],
          ),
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

  Widget _buildButton({
    required String text,
    required VoidCallback onPressed,
    bool enabled = true,
  }) {
    final isEnabled = enabled && !_isLoading;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isEnabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled
              ? SecureSphereColors.pacificBlue
              : SecureSphereColors.paleSlate.withValues(alpha: 0.3),
          foregroundColor: SecureSphereColors.inkBlack,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          _isLoading ? 'PLEASE WAIT…' : text,
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isEnabled ? SecureSphereColors.inkBlack : Colors.white54,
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
          _buildCheckRow(
              "One special character (!@#\$%^&*)", _hasSpecialChar),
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

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? onToggleVisibility,
    TextInputType keyboardType = TextInputType.text,
    FocusNode? focusNode,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          focusNode: focusNode,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: hint,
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
            suffixIcon: isPassword
                ? TextButton(
              onPressed: onToggleVisibility,
              child: Text(
                obscureText ? 'SHOW' : 'HIDE',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.pacificBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
                : null,
          ),
        ),
      ],
    );
  }
}