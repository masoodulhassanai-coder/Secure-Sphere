import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/custom_colors.dart';
import '../repository/user.dart';
import '../widgets/custom_alert.dart';
import '../widgets/smooth_page_route.dart';
import '../services/otp_service.dart';
import 'profile_pic_screen.dart';
import 'signup_screen.dart';

class VerifyOtpScreen extends StatefulWidget {
  final String email;
  const VerifyOtpScreen({super.key, required this.email});

  @override
  State<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends State<VerifyOtpScreen>
    with WidgetsBindingObserver {
  final _otpController = TextEditingController();
  final _otpFocusNode = FocusNode();
  final _userRepository = UserRepository();
  final _otpService = OtpService();

  int _secondsRemaining = 900;
  Timer? _timer;
  bool _isLoading = false;
  bool _isSendingEmail = true;

  int _requestId = 0;
  bool _disposed = false;

  // 👈 FIX: hold a reference so we can cancel it on dispose
  Timer? _refocusTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sendInitialOtp();
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _otpFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _refocusTimer?.cancel(); // 👈 FIX
    _otpController.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  // 👈 FIX: more robust refocus on resume — unfocus first, then request,
  // retried at multiple delays for different OEM keyboards.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_disposed || !mounted || _isSendingEmail) return;
    _scheduleRefocus(attempt: 0);
  }

  void _scheduleRefocus({required int attempt}) {
    if (_disposed || !mounted) return;
    // Multiple attempts — some Android keyboards need a bit longer after resume.
    const delays = [300, 600, 1000];
    if (attempt >= delays.length) return;

    _refocusTimer?.cancel();
    _refocusTimer = Timer(Duration(milliseconds: delays[attempt]), () {
      if (_disposed || !mounted) return;

      // Clear stale "focused but keyboard hidden" state, then re-request.
      _otpFocusNode.unfocus();
      Future.delayed(const Duration(milliseconds: 60), () {
        if (_disposed || !mounted) return;
        _otpFocusNode.requestFocus();
      });

      // Schedule the next attempt in case this one is dropped.
      _scheduleRefocus(attempt: attempt + 1);
    });
  }

  Future<void> _sendInitialOtp() async {
    final runId = ++_requestId;
    final success = await _otpService.generateOtp(
      widget.email,
      purpose: 'verify_email',
    );
    if (!mounted || _disposed || runId != _requestId) return;

    setState(() => _isSendingEmail = false);

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && !_disposed) _otpFocusNode.requestFocus();
    });

    if (success) {
      CustomAlert.show(context,
          message: "OTP sent to ${widget.email}", type: 'success');
    } else {
      CustomAlert.show(context,
          message: "Failed to send OTP. Check internet.", type: 'error');
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (!mounted || _disposed) return;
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

  Future<void> _handleVerify() async {
    final enteredOtp = _otpController.text.trim();

    if (enteredOtp.length < 6) {
      CustomAlert.show(context,
          message: "Please enter the full 6-digit OTP.", type: 'warning');
      return;
    }

    final runId = ++_requestId;
    setState(() => _isLoading = true);

    final isCorrect = await _otpService.verifyOtp(
      widget.email,
      enteredOtp,
      purpose: 'verify_email',
    );
    if (!mounted || _disposed || runId != _requestId) return;

    if (isCorrect) {
      await _userRepository.verifyUser();
      if (!mounted || _disposed || runId != _requestId) return;

      CustomAlert.show(context, message: "Email Verified!", type: 'success');
      Navigator.of(context).pushReplacement(
        SmoothPageRoute(builder: (context) => const ProfilePicScreen()),
      );
    } else {
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "Invalid or expired OTP.", type: 'error');
    }
  }

  Future<void> _handleResend() async {
    setState(() {
      _secondsRemaining = 900;
      _isSendingEmail = true;
    });
    _otpController.clear();

    final runId = ++_requestId;
    final success = await _otpService.generateOtp(
      widget.email,
      purpose: 'verify_email',
    );
    if (!mounted || _disposed || runId != _requestId) return;

    setState(() => _isSendingEmail = false);
    if (success) {
      _startTimer();
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted && !_disposed) _otpFocusNode.requestFocus();
      });
      CustomAlert.show(context,
          message: "New OTP sent to your email.", type: 'success');
    }
  }

  Future<void> _handleChangeEmail() async {
    await _userRepository.deleteUnverifiedUser();
    if (!mounted || _disposed) return;
    Navigator.of(context).pushReplacement(
      SmoothPageRoute(builder: (context) => const CreateAccountScreen()),
    );
  }

  String _formatTime(int seconds) {
    final minutes = (seconds / 60).floor();
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Widget _buildOtpBoxes() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque, // 👈 FIX: taps anywhere on the row work
      onTap: () {
        if (_disposed || !mounted) return;
        // 👈 FIX: unfocus-then-refocus so the keyboard reliably re-opens
        _otpFocusNode.unfocus();
        Future.delayed(const Duration(milliseconds: 60), () {
          if (mounted && !_disposed) _otpFocusNode.requestFocus();
        });
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 👈 FIX: 1x1 + Opacity(0.01) instead of 0x0.
          // Zero-size fields can't hold keyboard focus after the app is
          // backgrounded on many Android OEMs (Samsung, Xiaomi, etc.).
          Positioned(
            width: 1,
            height: 1,
            child: Opacity(
              opacity: 0.01,
              child: TextField(
                controller: _otpController,
                focusNode: _otpFocusNode,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(6),
                  FilteringTextInputFormatter.digitsOnly,
                ],
                autofocus: true,
                showCursor: false,
                enableInteractiveSelection: false,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(6, (index) {
              final isFilled = index < _otpController.text.length;
              final isCurrent = index == _otpController.text.length;
              return Container(
                width: 45,
                height: 55,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isCurrent
                        ? SecureSphereColors.pacificBlue
                        : isFilled
                        ? SecureSphereColors.laserGreen
                        : SecureSphereColors.paleSlate
                        .withValues(alpha: 0.2),
                    width: 1.5,
                  ),
                ),
                child: Text(
                  isFilled ? _otpController.text[index] : '',
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 24.0,
            vertical: 32.0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.mark_email_unread,
                color: SecureSphereColors.pacificBlue,
                size: 48,
              ),
              const SizedBox(height: 32),
              const Text(
                'VERIFY EMAIL',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the 6-digit code sent to ${widget.email}',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 48),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: _isSendingEmail
                    ? _buildSendingState()
                    : _buildVerifyForm(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSendingState() {
    return Center(
      key: const ValueKey('otp-sending'),
      child: Column(
        children: [
          const Icon(
            Icons.hourglass_top,
            color: SecureSphereColors.pacificBlue,
            size: 28,
          ),
          const SizedBox(height: 16),
          Text(
            "Contacting Secure Server...",
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerifyForm() {
    return Column(
      key: const ValueKey('otp-verify-form'),
      children: [
        _buildOtpBoxes(),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _secondsRemaining > 0
                  ? 'Expires in ${_formatTime(_secondsRemaining)}'
                  : 'OTP Expired',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: _secondsRemaining > 0
                    ? SecureSphereColors.paleSlate
                    : SecureSphereColors.alertRed,
                fontSize: 12,
              ),
            ),
            if (_secondsRemaining == 0)
              TextButton(
                onPressed: _handleResend,
                child: const Text(
                  'Resend OTP',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.pacificBlue,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed:
            (_isLoading || _secondsRemaining == 0) ? null : _handleVerify,
            style: ElevatedButton.styleFrom(
              backgroundColor: SecureSphereColors.pacificBlue,
              foregroundColor: SecureSphereColors.inkBlack,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              _isLoading ? 'VERIFYING…' : 'VERIFY',
              style: const TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: _handleChangeEmail,
            child: const Text(
              'Wrong email? Change it here',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
              ),
            ),
          ),
        ),
      ],
    );
  }
}