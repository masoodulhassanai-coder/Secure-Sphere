import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../services/breach_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';

class EmailCheckScreen extends StatefulWidget {
  const EmailCheckScreen({super.key});

  @override
  State<EmailCheckScreen> createState() => _EmailCheckScreenState();
}

class _EmailCheckScreenState extends State<EmailCheckScreen> {
  final _emailController = TextEditingController();
  final _breachService = BreachService();

  bool _isLoading = false;
  BreachResult? _result;

  int _requestId = 0;
  bool _disposed = false;

  // Simple email regex for validation
  static final _emailRegex = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _checkEmail() async {
    final email = _emailController.text.trim();
    if (!_emailRegex.hasMatch(email)) {
      CustomAlert.show(context,
          message: "Please enter a valid email address.", type: 'warning');
      return;
    }

    FocusScope.of(context).unfocus();
    final runId = ++_requestId;

    setState(() {
      _isLoading = true;
      _result = null;
    });

    try {
      final result = await _breachService.checkEmailBreaches(email);
      if (!mounted || _disposed || runId != _requestId) return;

      setState(() {
        _result = result;
        _isLoading = false;
      });

      // 👇 FIX: Removed the CustomAlert popup for errors here.
      // The screen already shows an Amber "CHECK FAILED" card, so we don't need a popup.

    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context, message: "Unexpected error: ${e.toString()}", type: 'error');
    }
  }

  void _clearInput() {
    _emailController.clear();
    setState(() {
      _result = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      // 👇 FIX: Prevents keyboard from hiding the results
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'EMAIL BREACH CHECK',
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
          key: ValueKey('email-check-loader'),
          state: LoaderState.loading,
        )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('email-check-content'),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Check if your email has been exposed in known data breaches. '
                'If found, you should change your passwords immediately.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),

          _buildTextField(
            label: 'EMAIL ADDRESS',
            hint: 'e.g., you@example.com',
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _checkEmail,
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                foregroundColor: SecureSphereColors.inkBlack,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'CHECK FOR BREACHES',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          const SizedBox(height: 40),

          if (_result != null) _buildResultFor(_result!),
        ],
      ),
    );
  }

  Widget _buildResultFor(BreachResult result) {
    switch (result.type) {
      case BreachResultType.clean:
        return _buildResultCard(
          color: SecureSphereColors.laserGreen,
          icon: Icons.verified_user,
          title: 'NO BREACHES FOUND',
          description:
          'This email was not found in any known data breaches. Keep your '
              'passwords strong and unique. (Note: This only checks known breaches, '
              'not future ones).',
        );

      case BreachResultType.breached:
        return _buildResultCard(
          color: SecureSphereColors.alertRed,
          icon: Icons.warning_amber_rounded,
          title: 'EMAIL COMPROMISED',
          description:
          'Your email was found in ${result.breachCount} known data breach(es).\n\n'
              'You should immediately change the password for this email, '
              'especially for banking, social media, and your primary email account.',
        );

      case BreachResultType.error:
        return _buildResultCard(
          color: SecureSphereColors.amber,
          icon: Icons.error_outline,
          title: 'CHECK FAILED',
          description: result.errorMessage ??
              'Could not complete the check. This is NOT a confirmation that '
                  'your email is safe — please try again later.',
        );
    }
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType? keyboardType,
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
          keyboardType: keyboardType,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
          // 👇 FIX: Removed onChanged to stop screen rebuilds on every keystroke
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
            // 👇 FIX: Only the Clear button rebuilds when you type
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, child) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(
                    Icons.clear,
                    color: SecureSphereColors.paleSlate,
                  ),
                  onPressed: _clearInput,
                  tooltip: 'Clear input',
                );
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