import 'package:flutter/material.dart';
import '../../theme/custom_colors.dart';
import '../../repository/user.dart';
import '../../services/biometric_service.dart';
import '../../widgets/smooth_page_route.dart';
import 'signup_screen.dart';
import 'login_screen.dart';
import 'verify_otp_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  double _progress = 0.0;
  final _userRepository = UserRepository();
  final _biometricService = BiometricService();

  // ignore: unused_field
  bool _biometricsAvailable = false;

  late AnimationController _floatController;
  late Animation<double> _floatAnimation;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: 0.0, end: -10.0).animate(
      CurvedAnimation(
        parent: _floatController,
        curve: Curves.easeInOut,
      ),
    );

    _startLoading();
  }

  @override
  void dispose() {
    _disposed = true;
    _floatController.dispose();
    super.dispose();
  }

  Future<void> _startLoading() async {
    _checkBiometricsEarly();

    // Animate progress bar (non-blocking to real init — cosmetic)
    for (int i = 1; i <= 100; i++) {
      await Future.delayed(const Duration(milliseconds: 25));
      if (!mounted || _disposed) return;
      setState(() => _progress = i / 100);
    }

    final user = await _userRepository.getUser();
    if (!mounted || _disposed) return;

    if (user == null) {
      Navigator.of(context).pushReplacement(
        SmoothPageRoute(builder: (context) => const CreateAccountScreen()),
      );
    } else if (!user.isVerified) {
      Navigator.of(context).pushReplacement(
        SmoothPageRoute(
          builder: (context) => VerifyOtpScreen(email: user.email),
        ),
      );
    } else if (user.profilePic == null) {
      await _userRepository.updateProfilePic(
        'assets/profile_pics/avatar1.png',
      );
      if (!mounted || _disposed) return;
      Navigator.of(context).pushReplacement(
        SmoothPageRoute(builder: (context) => const LoginScreen()),
      );
    } else {
      Navigator.of(context).pushReplacement(
        SmoothPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  Future<void> _checkBiometricsEarly() async {
    try {
      final canCheck = await _biometricService.canCheckBiometrics();
      if (!mounted || _disposed) return;
      final isEnabled = await _userRepository.isBiometricEnabled();
      if (!mounted || _disposed) return;

      final available = canCheck && isEnabled;
      setState(() => _biometricsAvailable = available);
      BiometricService.cachedBiometricEnabled = available;
    } catch (_) {
      // Silent fail — biometrics unavailable doesn't block splash.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _floatAnimation,
                        builder: (context, child) {
                          return Transform.translate(
                            offset: Offset(0, _floatAnimation.value),
                            child: child,
                          );
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: SecureSphereColors.pacificBlue
                                    .withValues(alpha: 0.25),
                                blurRadius: 50,
                                spreadRadius: 15,
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/images/logo.png',
                            width: 160,
                            height: 160,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.security,
                                color: SecureSphereColors.pacificBlue,
                                size: 90,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 48),

                      Text(
                        'CYBER DEFENSE',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.pacificBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 4.0,
                        ),
                      ),
                      const SizedBox(height: 16),

                      const Text(
                        'SECURE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6.0,
                          height: 1.1,
                        ),
                      ),

                      const Text(
                        'SPHERE',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6.0,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'INITIALIZING',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.8),
                      fontSize: 10,
                      letterSpacing: 2.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${(_progress * 100).toInt()}%',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.8),
                      fontSize: 10,
                      letterSpacing: 2.0,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Data-viz startup progress bar (not a spinner) — kept.
              Container(
                height: 2,
                width: double.infinity,
                color: SecureSphereColors.prussianBlue,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: _progress,
                  child: Container(
                    decoration: BoxDecoration(
                      color: SecureSphereColors.laserGreen,
                      boxShadow: [
                        BoxShadow(
                          color: SecureSphereColors.laserGreen
                              .withValues(alpha: 0.8),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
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
}