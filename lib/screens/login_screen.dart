import 'package:flutter/material.dart';
import '../../theme/custom_colors.dart';
import '../../repository/user.dart';
import '../../widgets/custom_alert.dart';
import '../../widgets/smooth_page_route.dart';
import '../../services/biometric_service.dart';
import 'dashboard_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _canUseBiometrics = false;

  final _userRepository = UserRepository();
  final _biometricService = BiometricService();

  int _requestId = 0;
  int _loginId = 0;
  int _bioId = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _loginId++;
    _bioId++;
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ═════════════════════════════════════════════════════════════
  // BIOMETRIC AVAILABILITY (boot)
  // ═════════════════════════════════════════════════════════════

  Future<void> _checkBiometrics() async {
    if (BiometricService.cachedBiometricEnabled != null) {
      if (!mounted || _disposed) return;
      setState(() {
        _canUseBiometrics = BiometricService.cachedBiometricEnabled!;
      });
      return;
    }

    final runId = ++_requestId;
    final canCheck = await _biometricService.canCheckBiometrics();
    if (!mounted || _disposed || runId != _requestId) return;

    final isEnabled = await _userRepository.isBiometricEnabled();
    if (!mounted || _disposed || runId != _requestId) return;

    setState(() {
      _canUseBiometrics = canCheck && isEnabled;
    });
    BiometricService.cachedBiometricEnabled = _canUseBiometrics;
  }

  // ═════════════════════════════════════════════════════════════
  // NAVIGATE TO DASHBOARD (single place, no alert mixing)
  // ─────────────────────────────────────────────────────────────
  // Called AFTER the async work is done and validated.
  // The success message is shown on the Dashboard, NOT here.
  // ═════════════════════════════════════════════════════════════

  void _goToDashboard({required String welcomeMessage}) {
    if (!mounted || _disposed) return;
    Navigator.of(context).pushReplacement(
      SmoothPageRoute(
        builder: (context) => DashboardScreen(
          welcomeMessage: welcomeMessage,
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════
  // MANUAL LOGIN
  // ═════════════════════════════════════════════════════════════

  Future<void> _handleLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter your username and password.",
          type: 'warning');
      return;
    }

    final runId = ++_loginId;
    setState(() => _isLoading = true);

    try {
      final user = await _userRepository.login(username, password);
      if (!mounted || _disposed || runId != _loginId) return;

      if (user == null) {
        setState(() => _isLoading = false);
        CustomAlert.show(context,
            message: "Invalid username or password.", type: 'error');
        return;
      }

      // Success: no alert on this screen — let the transition happen
      // cleanly and show the welcome on the Dashboard.
      _goToDashboard(welcomeMessage: "Welcome back, ${user.firstName}!");
    } catch (e) {
      if (!mounted || _disposed || runId != _loginId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "An error occurred during login.", type: 'error');
    }
  }

  // ═════════════════════════════════════════════════════════════
  // BIOMETRIC LOGIN
  // ═════════════════════════════════════════════════════════════

  Future<void> _handleBiometricLogin() async {
    if (_isLoading) return;          // guard double-tap
    final runId = ++_bioId;
    setState(() => _isLoading = true); // ← now spinner covers bio too

    try {
      final authenticated =
      await _biometricService.authenticateUser();
      if (!mounted || _disposed || runId != _bioId) return;

      if (!authenticated) {
        setState(() => _isLoading = false);
        CustomAlert.show(context,
            message: "Fingerprint authentication failed.", type: 'error');
        return;
      }

      final user = await _userRepository.getUser();
      if (!mounted || _disposed || runId != _bioId) return;

      if (user == null) {
        setState(() => _isLoading = false);
        CustomAlert.show(context,
            message: "No user found. Please login manually.", type: 'error');
        return;
      }

      _goToDashboard(
        welcomeMessage:
        "Fingerprint Verified — Welcome back, ${user.firstName}!",
      );
    } catch (e) {
      if (!mounted || _disposed || runId != _bioId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "Biometric login error.", type: 'error');
    }
  }

  // ═════════════════════════════════════════════════════════════
  // BUILD
  // ═════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final busy = _isLoading;

    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // LOGO
                ClipOval(
                  child: Image.asset(
                    'assets/images/logo.png',
                    width: 100,
                    height: 100,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.security,
                      color: SecureSphereColors.pacificBlue,
                      size: 100,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // TITLE
                const Text(
                  'WELCOME BACK',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Login to Secure Sphere',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 40),

                // USERNAME
                TextField(
                  controller: _usernameController,
                  enabled: !busy,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                  ),
                  decoration:
                  _inputDecoration('Username', Icons.person_outline),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 20),

                // PASSWORD
                TextField(
                  controller: _passwordController,
                  enabled: !busy,
                  obscureText: _obscurePassword,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                  ),
                  decoration:
                  _inputDecoration('Password', Icons.lock_outline)
                      .copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: SecureSphereColors.paleSlate,
                        size: 20,
                      ),
                      onPressed: busy
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => busy ? null : _handleLogin(),
                ),
                const SizedBox(height: 12),

                // FORGOT PASSWORD
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: busy
                        ? null
                        : () {
                      Navigator.of(context).push(
                        SmoothPageRoute(
                          builder: (context) =>
                          const ForgotPasswordScreen(),
                        ),
                      );
                    },
                    child: const Text(
                      'FORGOT PASSWORD?',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.pacificBlue,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // LOGIN BUTTON — spinner inside, not text swap
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: busy ? null : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SecureSphereColors.pacificBlue,
                      disabledBackgroundColor:
                      SecureSphereColors.pacificBlue
                          .withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: busy
                        ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SecureSphereColors.inkBlack,
                      ),
                    )
                        : const Text(
                      'LOGIN',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: SecureSphereColors.inkBlack,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // BIOMETRICS
                if (_canUseBiometrics)
                  IconButton(
                    onPressed: busy ? null : _handleBiometricLogin,
                    icon: Icon(
                      Icons.fingerprint,
                      size: 48,
                      color: busy
                          ? SecureSphereColors.laserGreen
                          .withValues(alpha: 0.4)
                          : SecureSphereColors.laserGreen,
                    ),
                    tooltip: 'Login with Biometrics',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        fontFamily: 'Orbitron',
        color: SecureSphereColors.paleSlate,
      ),
      prefixIcon:
      Icon(icon, color: SecureSphereColors.pacificBlue, size: 20),
      filled: true,
      fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: SecureSphereColors.pacificBlue,
          width: 1.5,
        ),
      ),
    );
  }
}