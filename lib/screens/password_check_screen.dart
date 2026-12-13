import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../services/password_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class PasswordCheckScreen extends StatefulWidget {
  const PasswordCheckScreen({super.key});

  @override
  State<PasswordCheckScreen> createState() => _PasswordCheckScreenState();
}

class _PasswordCheckScreenState extends State<PasswordCheckScreen> {
  final _passwordController = TextEditingController();
  final _passwordService = PasswordService();

  bool _isLoading = false;
  bool _hasSearched = false;
  bool _obscureText = true;
  int _leakCount = 0;

  int _requestId = 0;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _checkPassword() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter a password to check.", type: 'warning');
      return;
    }

    FocusScope.of(context).unfocus();
    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _hasSearched = false;
    });

    try {
      final count = await _passwordService.checkPasswordLeaks(password);
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() {
        _leakCount = count;
        _hasSearched = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context, message: e.toString(), type: 'error');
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
          'PASSWORD LEAK CHECK',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _isLoading
            ? const CustomLoader(
          key: ValueKey('password-check-loader'),
          state: LoaderState.loading,
        )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('password-check-content'),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Check if a password has been exposed in a data breach. Your password is never sent over the internet.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),

          _buildTextField(
            label: 'PASSWORD',
            hint: 'Enter password to check',
            controller: _passwordController,
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _checkPassword,
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                foregroundColor: SecureSphereColors.inkBlack,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'CHECK PASSWORD',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          const SizedBox(height: 40),

          if (_hasSearched) ...[
            if (_leakCount == 0) ...[
              _buildResultCard(
                color: SecureSphereColors.laserGreen,
                icon: Icons.check_circle_outline,
                title: 'PASSWORD IS SAFE',
                description:
                'This password was not found in any known data breaches. You can safely use it.',
              ),
            ] else ...[
              _buildLeakedCard(),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildLeakedCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: SecureSphereColors.alertRed.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SecureSphereColors.alertRed.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: SecureSphereColors.alertRed.withValues(alpha: 0.2),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            child: Column(
              children: [
                const Text(
                  'EXPOSED IN BREACHES',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.alertRed,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _leakCount.toString(),
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.alertRed,
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'TIMES',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.alertRed,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4.0,
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                const Icon(
                  Icons.gpp_bad,
                  color: SecureSphereColors.alertRed,
                  size: 40,
                ),
                const SizedBox(height: 12),
                const Text(
                  'DANGEROUS PASSWORD',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.alertRed,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This password has been found in multiple data breaches. Hackers use these lists to break into accounts. Do NOT use this password.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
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
          obscureText: _obscureText,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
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
            suffixIcon: IconButton(
              icon: Icon(
                _obscureText ? Icons.visibility_off : Icons.visibility,
                color: SecureSphereColors.paleSlate,
              ),
              onPressed: () {
                setState(() => _obscureText = !_obscureText);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultCard({
    required Color color,
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 50),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}