import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../theme/custom_colors.dart';
import '../repository/user.dart';
import '../models/user.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';
import '../widgets/smooth_page_route.dart';
import '../services/otp_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _userRepository = UserRepository();
  final _otpService = OtpService();
  final ImagePicker _picker = ImagePicker();

  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _currentPasswordController = TextEditingController();

  UserModel? _user;
  bool _isLoading = true;
  bool _isSaving = false;
  File? _tempPickedImage;
  String? _selectedAvatarPath;
  String? _loadError;

  String _originalEmail = "";

  int _loadId = 0;
  int _saveId = 0;
  bool _disposed = false;

  final List<String> _defaultAvatars = [
    'assets/profile_pics/avatar1.png',
    'assets/profile_pics/avatar2.png',
    'assets/profile_pics/avatar3.png',
    'assets/profile_pics/avatar4.png',
    'assets/profile_pics/avatar5.png',
  ];

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    _saveId++;
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _currentPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final runId = ++_loadId;
    try {
      final user = await _userRepository.getUser();
      if (!mounted || _disposed || runId != _loadId) return;

      if (user != null) {
        setState(() {
          _user = user;
          _nameController.text = user.firstName ?? '';
          _usernameController.text = user.username ?? '';
          _emailController.text = user.email ?? '';
          _originalEmail = user.email ?? '';
          _selectedAvatarPath = user.profilePic;
          _isLoading = false;
          _loadError = null;
        });
      } else {
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load user profile.';
        });
      }
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      // 👈 FIX: Added maxWidth, maxHeight, and imageQuality to shrink the image at the source
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 500,
        maxHeight: 500,
        imageQuality: 80,
      );
      if (pickedFile == null) return;

      final CroppedFile? croppedFile = await ImageCropper().cropImage(
        sourcePath: pickedFile.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Profile Picture',
            toolbarColor: SecureSphereColors.inkBlack,
            toolbarWidgetColor: SecureSphereColors.pacificBlue,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
          ),
          IOSUiSettings(
            title: 'Crop Profile Picture',
            aspectRatioLockEnabled: true,
          ),
        ],
      );

      if (croppedFile != null && mounted && !_disposed) {
        setState(() {
          _tempPickedImage = File(croppedFile.path);
          _selectedAvatarPath = null;
        });
      }
    } catch (e) {
      if (!mounted || _disposed) return;
      CustomAlert.show(context,
          message: "Could not crop image.", type: 'error');
    }
  }

  Future<String> _saveImagePermanently(File image) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final fileName =
          'profile_${DateTime.now().millisecondsSinceEpoch}${p.extension(image.path)}';
      final saved = await image.copy(p.join(dir.path, fileName));
      return saved.path;
    } catch (e) {
      debugPrint("Error saving image: $e");
      return "";
    }
  }

  Future<void> _saveProfile() async {
    if (_nameController.text.trim().isEmpty ||
        _usernameController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty) {
      CustomAlert.show(context,
          message: "Please fill all fields.", type: 'warning');
      return;
    }

    if (_currentPasswordController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Enter your current password to save changes.",
          type: 'warning');
      return;
    }

    final nameText = _nameController.text.trim();
    final userText = _usernameController.text.trim();
    final emailText = _emailController.text.trim();
    final pwdText = _currentPasswordController.text;
    final pickedImage = _tempPickedImage;
    final avatarPath = _selectedAvatarPath;

    final runId = ++_saveId;
    setState(() => _isSaving = true);

    try {
      final isPasswordCorrect = await _userRepository.verifyPassword(pwdText);
      if (!mounted || _disposed || runId != _saveId) return;
      if (!isPasswordCorrect) {
        setState(() => _isSaving = false);
        CustomAlert.show(context,
            message: "Current password is incorrect.", type: 'error');
        return;
      }

      String finalEmail = emailText;
      String newEmailToSave = _originalEmail;

      if (finalEmail != _originalEmail) {
        final isTaken =
        await _userRepository.isEmailTaken(finalEmail, _user!.id!);
        if (!mounted || _disposed || runId != _saveId) return;
        if (isTaken) {
          setState(() => _isSaving = false);
          CustomAlert.show(context,
              message: "This email is already registered.", type: 'error');
          return;
        }

        final sent = await _otpService.generateOtp(
          finalEmail,
          purpose: 'change_email',
        );
        if (!mounted || _disposed || runId != _saveId) return;
        if (!sent) {
          setState(() => _isSaving = false);
          CustomAlert.show(context,
              message: "Failed to send OTP. Check internet.", type: 'error');
          return;
        }

        final verified = await Navigator.push<bool>(
          context,
          SmoothPageRoute(
            builder: (context) => OtpVerifyScreen(
              email: finalEmail,
              purpose: 'change_email',
            ),
          ),
        );

        if (!mounted || _disposed) return;

        if (verified != true) {
          setState(() => _isSaving = false);
          CustomAlert.show(context,
              message: "Email change cancelled.", type: 'info');
          return;
        }

        newEmailToSave = finalEmail;
      }

      String finalImagePath = avatarPath ??
          _user?.profilePic ??
          'assets/profile_pics/avatar1.png';
      if (pickedImage != null) {
        final savedPath = await _saveImagePermanently(pickedImage);
        if (!mounted || _disposed || runId != _saveId) return;
        if (savedPath.isNotEmpty) finalImagePath = savedPath;
      }

      await _userRepository.updateUserProfile(
        id: _user!.id!,
        firstName: nameText,
        username: userText,
        email: newEmailToSave,
        profilePic: finalImagePath,
      );

      if (!mounted || _disposed || runId != _saveId) return;

      setState(() {
        _isSaving = false;
        _originalEmail = newEmailToSave;
      });
      CustomAlert.show(context,
          message: "Profile updated successfully!", type: 'success');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted || _disposed || runId != _saveId) return;
      setState(() => _isSaving = false);
      CustomAlert.show(context,
          message: "Failed to update profile.", type: 'error');
    }
  }

  Widget _buildAvatarPreview() {
    if (_tempPickedImage != null) {
      // 👈 FIX: Added gaplessPlayback and cacheWidth
      return CircleAvatar(
        radius: 55,
        backgroundColor: Colors.grey.shade800,
        child: ClipOval(
          child: Image.file(
            _tempPickedImage!,
            width: 110,
            height: 110,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: 300,
            cacheHeight: 300,
          ),
        ),
      );
    }
    if (_selectedAvatarPath != null && _selectedAvatarPath!.isNotEmpty) {
      if (File(_selectedAvatarPath!).existsSync()) {
        // 👈 FIX: Added gaplessPlayback and cacheWidth
        return CircleAvatar(
          radius: 55,
          backgroundColor: Colors.grey.shade800,
          child: ClipOval(
            child: Image.file(
              File(_selectedAvatarPath!),
              width: 110,
              height: 110,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              cacheWidth: 300,
              cacheHeight: 300,
            ),
          ),
        );
      }
      final assetPath = _selectedAvatarPath!.startsWith('assets/')
          ? _selectedAvatarPath!
          : 'assets/$_selectedAvatarPath';
      return CircleAvatar(
        radius: 55,
        backgroundColor: Colors.grey.shade800,
        child: ClipOval(
          child: Image.asset(
            assetPath,
            width: 110,
            height: 110,
            fit: BoxFit.cover,
            errorBuilder: (c, e, s) => const Icon(
              Icons.person,
              size: 55,
              color: Colors.white,
            ),
          ),
        ),
      );
    }
    return const CircleAvatar(
      radius: 55,
      backgroundColor: Colors.grey,
      child: Icon(Icons.person, size: 55, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const CustomLoader(
        key: ValueKey('edit-profile-loader'),
        state: LoaderState.loading,
      );
    }

    if (_loadError != null) {
      return CustomLoader(
        key: const ValueKey('edit-profile-error'),
        state: LoaderState.error,
        errorMessage: _loadError,
        onRetry: () {
          setState(() {
            _isLoading = true;
            _loadError = null;
          });
          _loadUser();
        },
      );
    }

    return _buildContent();
  }

  Widget _buildContent() {
    return Scaffold(
      key: const ValueKey('edit-profile-content'),
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'EDIT PROFILE',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                _buildAvatarPreview(),
                GestureDetector(
                  onTap: _pickFromGallery,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(
                      color: SecureSphereColors.pacificBlue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      color: Colors.black,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'CHOOSE AVATAR',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 70,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _defaultAvatars.length,
                itemBuilder: (context, index) {
                  final path = _defaultAvatars[index];
                  final selected =
                      _selectedAvatarPath == path && _tempPickedImage == null;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedAvatarPath = path;
                        _tempPickedImage = null;
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? SecureSphereColors.pacificBlue
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          path,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            width: 60,
                            height: 60,
                            color: Colors.grey.shade800,
                            child: const Icon(
                              Icons.broken_image,
                              color: Colors.white38,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 32),
            _buildFieldLabel('REAL NAME'),
            _buildTextField(_nameController, 'Enter your real name'),
            const SizedBox(height: 20),
            _buildFieldLabel('USERNAME'),
            _buildTextField(_usernameController, 'Choose a username'),
            const SizedBox(height: 20),
            _buildFieldLabel('EMAIL ADDRESS'),
            _buildTextField(
              _emailController,
              'Enter your email',
              keyboardType: TextInputType.emailAddress,
            ),
            if (_emailController.text.trim() != _originalEmail &&
                _originalEmail.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.amber, size: 14),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'You will need to verify this email with an OTP',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: Colors.amber,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            _buildFieldLabel('CURRENT PASSWORD (required to save)'),
            _buildTextField(
              _currentPasswordController,
              'Enter your current password',
              isPassword: true,
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: SecureSphereColors.pacificBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _isSaving ? 'SAVING…' : 'SAVE CHANGES',
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.black,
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

  Widget _buildFieldLabel(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6.0, left: 4),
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
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String hint, {
        bool isPassword = false,
        TextInputType keyboardType = TextInputType.text,
      }) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      keyboardType: keyboardType,
      style: const TextStyle(
        fontFamily: 'Orbitron',
        color: Colors.white,
      ),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
          fontSize: 14,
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
}

// ==========================================
// OTP VERIFICATION SCREEN (secondary class in same file)
// ==========================================
class OtpVerifyScreen extends StatefulWidget {
  final String email;
  final String purpose;

  const OtpVerifyScreen({
    super.key,
    required this.email,
    this.purpose = 'change_email',
  });

  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  final OtpService _otpService = OtpService();
  final List<TextEditingController> _controllers =
  List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes =
  List.generate(6, (_) => FocusNode());

  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorMessage;
  int _resendCountdown = 0;
  bool _canResend = true;
  Timer? _resendTimer;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _disposed) return;
      _focusNodes[0].requestFocus();
    });
    _startResendCooldown();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    if (!mounted || _disposed) return;

    setState(() {
      _canResend = false;
      _resendCountdown = 30;
    });

    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _disposed) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendCountdown--;
        if (_resendCountdown <= 0) {
          _canResend = true;
          timer.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _resendTimer?.cancel();
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _otpValue => _controllers.map((c) => c.text).join();

  void _clearOtp() {
    for (var c in _controllers) {
      c.clear();
    }
    if (mounted && !_disposed) _focusNodes[0].requestFocus();
  }

  Future<void> _verify() async {
    final otp = _otpValue;
    if (otp.length != 6) {
      setState(() => _errorMessage = "Please enter all 6 digits.");
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    final isValid = await _otpService.verifyOtp(
      widget.email,
      otp,
      purpose: widget.purpose,
    );

    if (!mounted || _disposed) return;

    if (isValid) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isVerifying = false;
        _errorMessage = "Invalid or expired OTP. Please try again.";
      });
      _clearOtp();
    }
  }

  Future<void> _resend() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    final ok =
    await _otpService.generateOtp(widget.email, purpose: widget.purpose);

    if (!mounted || _disposed) return;

    setState(() {
      _isResending = false;
      _errorMessage = ok ? null : "Failed to resend OTP. Check internet.";
    });

    if (ok) {
      _clearOtp();
      _startResendCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "New OTP sent to your email",
            style: TextStyle(fontFamily: 'Orbitron'),
          ),
          backgroundColor: SecureSphereColors.pacificBlue,
        ),
      );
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
          'VERIFY EMAIL',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Center(
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.mark_email_read_outlined,
                    color: SecureSphereColors.pacificBlue,
                    size: 45,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Enter Verification Code',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "We sent a 6-digit code to",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.email,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.pacificBlue,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 40),
              Row(
                children: List.generate(6, (index) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index == 5 ? 0 : 8),
                      child: AspectRatio(
                        aspectRatio: 0.85,
                        child: TextField(
                          controller: _controllers[index],
                          focusNode: _focusNodes[index],
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 1,
                          style: const TextStyle(
                            fontFamily: 'Orbitron',
                            color: Colors.white,
                            fontSize: 24,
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
                                _focusNodes[index + 1].requestFocus();
                              } else {
                                _focusNodes[index].unfocus();
                              }
                            } else if (value.isEmpty && index > 0) {
                              _focusNodes[index - 1].requestFocus();
                            }
                          },
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontFamily: 'Orbitron',
                            color: Colors.redAccent,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              SizedBox(
                height: 55,
                child: ElevatedButton(
                  onPressed: _isVerifying ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SecureSphereColors.pacificBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _isVerifying ? 'VERIFYING…' : 'VERIFY',
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed:
                  (_isResending || !_canResend) ? null : _resend,
                  child: Text(
                    _isResending
                        ? 'SENDING…'
                        : _canResend
                        ? "Didn't receive code? RESEND"
                        : "Resend available in ${_resendCountdown}s",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: _canResend
                          ? SecureSphereColors.pacificBlue
                          : SecureSphereColors.paleSlate,
                      fontSize: 13,
                      fontWeight:
                      _canResend ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}