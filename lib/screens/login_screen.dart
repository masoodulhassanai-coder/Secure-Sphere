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

      if (user != null) {
        CustomAlert.show(context,
            message: "Welcome back, ${user.firstName}!", type: 'success');

        // 👈 FIX: Wait 400ms for the alert to slide down smoothly before page transition
        await Future.delayed(const Duration(milliseconds: 400));
        if (!mounted || _disposed || runId != _loginId) return;

        Navigator.of(context).pushReplacement(
          SmoothPageRoute(builder: (context) => const DashboardScreen()),
        );
      } else {
        setState(() => _isLoading = false);
        CustomAlert.show(context,
            message: "Invalid username or password.", type: 'error');
      }
    } catch (e) {
      if (!mounted || _disposed || runId != _loginId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "An error occurred during login.", type: 'error');
    }
  }

  Future<void> _handleBiometricLogin() async {
    final runId = ++_bioId;
    final authenticated = await _biometricService.authenticateUser();
    if (!mounted || _disposed || runId != _bioId) return;

    if (authenticated) {
      final user = await _userRepository.getUser();
      if (!mounted || _disposed || runId != _bioId) return;

      if (user != null) {
        CustomAlert.show(context,
            message: "Fingerprint Verified!", type: 'success');

        // 👈 FIX: Wait 400ms for the alert here too
        await Future.delayed(const Duration(milliseconds: 400));
        if (!mounted || _disposed || runId != _bioId) return;

        Navigator.of(context).pushReplacement(
          SmoothPageRoute(builder: (context) => const DashboardScreen()),
        );
      } else {
        CustomAlert.show(context,
            message: "No user found. Please login manually.", type: 'error');
      }
    } else {
      CustomAlert.show(context,
          message: "Fingerprint authentication failed.", type: 'error');
    }
  }

  @override
  Widget build(BuildContext context) {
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

                // USERNAME FIELD
                TextField(
                  controller: _usernameController,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                  ),
                  decoration: _inputDecoration('Username', Icons.person_outline),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 20),

                // PASSWORD FIELD
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                  ),
                  decoration: _inputDecoration('Password', Icons.lock_outline).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility,
                        color: SecureSphereColors.paleSlate,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _isLoading ? null : _handleLogin(),
                ),
                const SizedBox(height: 12),

                // FORGOT PASSWORD
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                      Navigator.of(context).push(
                        SmoothPageRoute(
                          builder: (context) => const ForgotPasswordScreen(),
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

                // LOGIN BUTTON
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SecureSphereColors.pacificBlue,
                      disabledBackgroundColor: SecureSphereColors.pacificBlue.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _isLoading ? 'LOGGING IN...' : 'LOGIN',
                      style: const TextStyle(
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
                    onPressed: _isLoading ? null : _handleBiometricLogin,
                    icon: const Icon(
                      Icons.fingerprint,
                      size: 48,
                      color: SecureSphereColors.laserGreen,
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
      prefixIcon: Icon(icon, color: SecureSphereColors.pacificBlue, size: 20),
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