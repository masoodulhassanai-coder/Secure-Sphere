import 'dart:async';
import 'package:flutter/material.dart';
import '../../theme/custom_colors.dart';
import '../../repository/user.dart';
import '../../widgets/custom_alert.dart';
import '../../widgets/smooth_page_route.dart';
import '../../services/breach_check_service.dart';
import 'login_screen.dart';
import 'verify_otp_screen.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final _firstNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  bool _hasMinLength = false;
  bool _hasUppercase = false;
  bool _hasLowercase = false;
  bool _hasNumber = false;
  bool _hasSpecialChar = false;

  final _breachService = BreachCheckService();
  bool _isCheckingBreach = false;
  bool? _isPasswordBreached;

  // Breach-on-blur state
  final Map<String, bool> _breachCache = {};
  String _lastCheckedPassword = '';
  int _breachRequestId = 0;

  final _userRepository = UserRepository();

  int _submitId = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_updateStrengthFlags);
    _passwordFocus.addListener(_onPasswordFocusChange);
  }

  @override
  void dispose() {
    _disposed = true;
    _submitId++;
    _breachRequestId++;
    _passwordController.removeListener(_updateStrengthFlags);
    _passwordFocus.removeListener(_onPasswordFocusChange);
    _passwordFocus.dispose();
    _firstNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onPasswordFocusChange() {
    if (_passwordFocus.hasFocus) return;
    _runBreachCheck();
  }

  void _updateStrengthFlags() {
    final p = _passwordController.text;
    setState(() {
      _hasMinLength = p.length >= 8;
      _hasUppercase = p.contains(RegExp(r'[A-Z]'));
      _hasLowercase = p.contains(RegExp(r'[a-z]'));
      _hasNumber = p.contains(RegExp(r'[0-9]'));
      _hasSpecialChar = p
          .contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\\[\]`~;]'));
    });
  }

  Future<void> _runBreachCheck({bool force = false}) async {
    if (!mounted || _disposed) return;

    final p = _passwordController.text;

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
      if (_passwordController.text != p) return;

      _breachCache[p] = breached;
      setState(() {
        _isPasswordBreached = breached;
        _isCheckingBreach = false;
      });
    } catch (_) {
      if (!mounted || _disposed || runId != _breachRequestId) return;
      if (_passwordController.text != p) return;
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
      _passwordController.text == _confirmPasswordController.text &&
          _confirmPasswordController.text.isNotEmpty;

  bool get _canSubmit =>
      _isPasswordStrong &&
          _passwordsMatch &&
          _isPasswordBreached == false &&
          !_isCheckingBreach &&
          !_isLoading;

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  Future<void> _handleCreateAccount() async {
    FocusScope.of(context).unfocus();

    final firstName = _firstNameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (firstName.isEmpty ||
        username.isEmpty ||
        email.isEmpty ||
        password.isEmpty) {
      CustomAlert.show(context,
          message: "Please fill in all fields.", type: 'error');
      return;
    }
    if (username.length < 3) {
      CustomAlert.show(context,
          message: "Username must be at least 3 characters.", type: 'warning');
      return;
    }
    if (!_isValidEmail(email)) {
      CustomAlert.show(context,
          message: "Please enter a valid email.", type: 'error');
      return;
    }
    if (!_isPasswordStrong) {
      CustomAlert.show(context,
          message: "Password does not meet all requirements.",
          type: 'warning');
      return;
    }
    if (password != confirmPassword) {
      CustomAlert.show(context,
          message: "Passwords do not match.", type: 'error');
      return;
    }

    final runId = ++_submitId;
    setState(() => _isLoading = true);

    try {
      // Final breach check if cache/state doesn't already know the answer.
      if (!(_lastCheckedPassword == password &&
          _isPasswordBreached == false)) {
        final breached = _breachCache.containsKey(password)
            ? _breachCache[password]!
            : await _breachService.isPasswordBreached(password);
        if (!mounted || _disposed || runId != _submitId) return;

        _breachCache[password] = breached;
        _lastCheckedPassword = password;

        if (breached) {
          setState(() {
            _isPasswordBreached = true;
            _isLoading = false;
          });
          CustomAlert.show(
            context,
            message:
            "This password has appeared in a data breach. Please choose a different one.",
            type: 'error',
          );
          return;
        }
        setState(() => _isPasswordBreached = false);
      }

      final exists = await _userRepository.checkIfUserExists();
      if (!mounted || _disposed || runId != _submitId) return;

      if (exists) {
        CustomAlert.show(context,
            message: "An account already exists on this device.",
            type: 'warning');
        Navigator.of(context).pushReplacement(
          SmoothPageRoute(builder: (context) => const LoginScreen()),
        );
        return;
      }

      await _userRepository.createUser(
        firstName: firstName,
        username: username,
        email: email,
        password: password,
      );
      if (!mounted || _disposed || runId != _submitId) return;

      CustomAlert.show(context,
          message: "Account created! Please verify your email.",
          type: 'success');
      Navigator.of(context).pushReplacement(
        SmoothPageRoute(builder: (context) => VerifyOtpScreen(email: email)),
      );
    } catch (e) {
      if (!mounted || _disposed || runId != _submitId) return;
      final errorMsg = e.toString().toLowerCase();
      if (errorMsg.contains('unique constraint failed')) {
        CustomAlert.show(context,
            message: "That Username or Email is already taken.", type: 'error');
      } else {
        CustomAlert.show(context,
            message: "Database Error: $e", type: 'error');
      }
    } finally {
      if (mounted && !_disposed && runId == _submitId) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SecureSphereColors.pacificBlue.withValues(alpha: 0.1),
                  border: Border.all(
                    color:
                    SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
                  ),
                ),
                child: const Icon(
                  Icons.security,
                  color: SecureSphereColors.pacificBlue,
                  size: 32,
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'SECURE YOUR DIGITAL WORLD',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.pacificBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'CREATE ACCOUNT',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 32),

              _buildTextField(
                label: 'FIRST NAME',
                hint: 'Enter your first name',
                controller: _firstNameController,
              ),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'USERNAME',
                hint: 'Choose a username',
                controller: _usernameController,
              ),
              if (_usernameController.text.isNotEmpty &&
                  _usernameController.text.trim().length < 3)
                _buildErrorHint("Username must be at least 3 characters"),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'EMAIL',
                hint: 'Enter your email',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
              ),
              if (_emailController.text.isNotEmpty &&
                  !_isValidEmail(_emailController.text.trim()))
                _buildErrorHint("Please enter a valid email"),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'PASSWORD',
                hint: 'Create a password',
                controller: _passwordController,
                isPassword: true,
                obscureText: _obscurePassword,
                onToggleVisibility: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                focusNode: _passwordFocus,
              ),
              const SizedBox(height: 12),
              _buildStrengthChecklist(),
              const SizedBox(height: 12),
              _buildBreachStatus(),
              const SizedBox(height: 16),
              _buildTextField(
                label: 'CONFIRM PASSWORD',
                hint: 'Repeat your password',
                controller: _confirmPasswordController,
                isPassword: true,
                obscureText: _obscureConfirmPassword,
                onToggleVisibility: () =>
                    setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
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
              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _canSubmit ? _handleCreateAccount : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _canSubmit
                        ? SecureSphereColors.pacificBlue
                        : SecureSphereColors.paleSlate.withValues(alpha: 0.3),
                    foregroundColor: SecureSphereColors.inkBlack,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    _isLoading ? 'CREATING…' : 'CREATE ACCOUNT',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _canSubmit
                          ? SecureSphereColors.inkBlack
                          : Colors.white54,
                    ),
                  ),
                ),
              ),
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

  Widget _buildErrorHint(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 13, color: Colors.redAccent),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.redAccent,
              fontSize: 11,
            ),
          ),
        ],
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
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
              ),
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