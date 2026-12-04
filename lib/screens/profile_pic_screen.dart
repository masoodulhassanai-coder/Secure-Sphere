import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../theme/custom_colors.dart';
import '../repository/user.dart';
import '../widgets/custom_alert.dart';
import '../widgets/smooth_page_route.dart';
import 'login_screen.dart';

class ProfilePicScreen extends StatefulWidget {
  const ProfilePicScreen({super.key});

  @override
  State<ProfilePicScreen> createState() => _ProfilePicScreenState();
}

class _ProfilePicScreenState extends State<ProfilePicScreen> {
  final _userRepository = UserRepository();
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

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
  void dispose() {
    _disposed = true;
    _saveId++;
    super.dispose();
  }

  Future<void> _pickAndCropImage() async {
    try {
      final XFile? image =
      await _picker.pickImage(source: ImageSource.gallery);
      if (image == null) return;
      if (!mounted || _disposed) return;

      final CroppedFile? croppedFile = await ImageCropper().cropImage(
        sourcePath: image.path,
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

      if (croppedFile != null) {
        if (!mounted || _disposed) return;
        setState(() => _isLoading = true);

        final Directory appDir = await getApplicationDocumentsDirectory();
        if (!mounted || _disposed) return;

        final String fileName =
            'profile_${DateTime.now().millisecondsSinceEpoch}${p.extension(croppedFile.path)}';
        final String newPath = p.join(appDir.path, fileName);
        final File savedImage = await File(croppedFile.path).copy(newPath);

        if (!mounted || _disposed) return;
        await _savePicAndContinue(savedImage.path);
      }
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "Could not crop image.", type: 'error');
    }
  }

  Future<void> _savePicAndContinue(String picPath) async {
    final runId = ++_saveId;
    setState(() => _isLoading = true);

    try {
      await _userRepository.updateProfilePic(picPath);
      if (!mounted || _disposed || runId != _saveId) return;

      // Show success confirmation BEFORE navigating (fix #7)
      CustomAlert.show(
        context,
        message: "Profile picture saved!",
        type: 'success',
      );

      // Give the user time to see the confirmation
      await Future.delayed(const Duration(milliseconds: 600));
      if (!mounted || _disposed || runId != _saveId) return;

      Navigator.of(context).pushReplacement(
        SmoothPageRoute(builder: (context) => const LoginScreen()),
      );
    } catch (e) {
      if (!mounted || _disposed || runId != _saveId) return;
      setState(() => _isLoading = false);
      CustomAlert.show(context,
          message: "Failed to save profile picture.", type: 'error');
    }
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
              const Text(
                'CHOOSE AVATAR',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Select an avatar below or pick one from your gallery.',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),

              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.0,
                ),
                itemCount: _defaultAvatars.length,
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: _isLoading
                        ? null
                        : () => _savePicAndContinue(_defaultAvatars[index]),
                    child: Container(
                      decoration: BoxDecoration(
                        color: SecureSphereColors.prussianBlue
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: SecureSphereColors.pacificBlue
                              .withValues(alpha: 0.3),
                          width: 2,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          _defaultAvatars[index],
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.broken_image,
                                    size: 30,
                                    color: SecureSphereColors.paleSlate,
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    "Not Found",
                                    style: TextStyle(
                                      fontFamily: 'Orbitron',
                                      fontSize: 8,
                                      color: SecureSphereColors.paleSlate,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 40),

              Row(
                children: [
                  Expanded(
                    child: Divider(
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text(
                      "OR",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate
                            .withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _isLoading ? null : _pickAndCropImage,
                  icon: const Icon(
                    Icons.photo_library,
                    color: SecureSphereColors.pacificBlue,
                  ),
                  label: const Text(
                    'BROWSE FROM GALLERY',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.pacificBlue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: SecureSphereColors.pacificBlue,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),

              if (_isLoading) ...[
                const SizedBox(height: 40),
                Center(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.hourglass_top,
                        color: SecureSphereColors.pacificBlue,
                        size: 28,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Saving profile...',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate
                              .withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}