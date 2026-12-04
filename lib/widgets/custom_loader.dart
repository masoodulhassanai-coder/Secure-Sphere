import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';

enum LoaderState { loading, noInternet, error }

class CustomLoader extends StatelessWidget {
  final LoaderState state;
  final String? errorMessage;
  final VoidCallback? onRetry;

  const CustomLoader({
    super.key,
    this.state = LoaderState.loading,
    this.errorMessage,
    this.onRetry,
  });

  /// Renders the app logo during loading, and a semantic icon for error states.
  Widget _buildLogoOrIcon() {
    if (state == LoaderState.loading) {
      return ClipOval(
        child: Image.asset(
          'assets/images/logo.png',
          width: 60,
          height: 60,
          fit: BoxFit.contain,
          // Graceful fallback if the asset is missing / not declared.
          errorBuilder: (_, __, ___) => const Icon(
            Icons.security,
            color: SecureSphereColors.pacificBlue,
            size: 60,
          ),
        ),
      );
    }

    final bool isNoInternet = state == LoaderState.noInternet;
    return Icon(
      isNoInternet ? Icons.wifi_off : Icons.error_outline,
      color: SecureSphereColors.alertRed,
      size: 60,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // APP LOGO / STATE ICON
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: SecureSphereColors.prussianBlue
                        .withValues(alpha: 0.5),
                    border: Border.all(
                      color: SecureSphereColors.pacificBlue
                          .withValues(alpha: 0.2),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: SecureSphereColors.pacificBlue
                            .withValues(alpha: 0.1),
                        blurRadius: 40,
                        spreadRadius: 10,
                      ),
                    ],
                  ),
                  child: _buildLogoOrIcon(),
                ),

                const SizedBox(height: 32),

                // APP NAME
                const Text(
                  'SECURE SPHERE',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3.0,
                  ),
                ),

                const SizedBox(height: 40),

                // DYNAMIC CONTENT
                if (state == LoaderState.loading) ...[
                  const _SmoothOrbitSpinner(),
                  const SizedBox(height: 16),
                  const Text(
                    'Please wait...',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                      letterSpacing: 1.0,
                    ),
                  ),
                ] else if (state == LoaderState.noInternet) ...[
                  const Text(
                    'No Internet Connection',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Please check your network and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildRetryButton(),
                ] else ...[
                  const Text(
                    'Connection Failed',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    errorMessage ?? 'An error occurred. Please try again.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildRetryButton(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRetryButton() {
    final enabled = onRetry != null;
    return SizedBox(
      height: 45,
      width: 150,
      child: ElevatedButton(
        onPressed: onRetry,
        style: ElevatedButton.styleFrom(
          backgroundColor: enabled
              ? SecureSphereColors.pacificBlue
              : SecureSphereColors.pacificBlue.withValues(alpha: 0.4),
          foregroundColor: SecureSphereColors.inkBlack,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: const Text(
          'TRY AGAIN',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontWeight: FontWeight.bold,
            fontSize: 12,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}

/// Simple, leak-free spinner.
/// Owns its AnimationController and disposes it properly.
/// Private — never used outside this file.
class _SmoothOrbitSpinner extends StatefulWidget {
  const _SmoothOrbitSpinner();

  @override
  State<_SmoothOrbitSpinner> createState() => _SmoothOrbitSpinnerState();
}

class _SmoothOrbitSpinnerState extends State<_SmoothOrbitSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            colors: [
              SecureSphereColors.pacificBlue.withValues(alpha: 0.0),
              SecureSphereColors.pacificBlue,
            ],
            stops: const [0.0, 1.0],
          ),
        ),
        child: Center(
          child: Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: SecureSphereColors.inkBlack,
            ),
          ),
        ),
      ),
    );
  }
}