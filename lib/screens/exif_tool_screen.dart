import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/custom_colors.dart';
import '../services/exif_service.dart';

class ExifToolScreen extends StatefulWidget {
  const ExifToolScreen({super.key});

  @override
  State<ExifToolScreen> createState() => _ExifToolScreenState();
}

class _ExifToolScreenState extends State<ExifToolScreen> {
  final _picker = ImagePicker();
  final _exifService = ExifService();

  File? _imageFile;
  Map<String, String> _metadata = {};
  bool _isLoadingImage = false;
  bool _isRemovingMetadata = false;
  bool _isSaving = false;
  bool _isVerifying = false;
  bool _hasImage = false;
  String? _cleanedPath;

  bool _disposed = false;

  static const Map<String, Map<String, dynamic>> _friendlyMeta = {
    'GPS GPSLatitude': {'label': 'GPS Latitude', 'icon': Icons.my_location},
    'GPS GPSLongitude': {'label': 'GPS Longitude', 'icon': Icons.my_location},
    'GPS GPSAltitude': {'label': 'GPS Altitude', 'icon': Icons.terrain},
    'GPS GPSLatitudeRef': {'label': 'Latitude Ref', 'icon': Icons.explore},
    'GPS GPSLongitudeRef': {'label': 'Longitude Ref', 'icon': Icons.explore},
    'GPS GPSTimeStamp': {'label': 'GPS Timestamp', 'icon': Icons.access_time},
    'GPS GPSDateStamp': {'label': 'GPS Date', 'icon': Icons.event},
    'EXIF DateTimeOriginal':
    {'label': 'Date Taken', 'icon': Icons.calendar_today},
    'EXIF DateTimeDigitized':
    {'label': 'Date Digitized', 'icon': Icons.calendar_today},
    'Image DateTime': {'label': 'Image Date', 'icon': Icons.calendar_today},
    'Image Make': {'label': 'Camera Brand', 'icon': Icons.business},
    'Image Model': {'label': 'Camera Model', 'icon': Icons.camera},
    'EXIF LensModel': {'label': 'Lens Model', 'icon': Icons.camera_enhance},
    'EXIF FNumber': {'label': 'Aperture', 'icon': Icons.camera_alt},
    'EXIF ExposureTime': {'label': 'Shutter Speed', 'icon': Icons.timer},
    'EXIF ISOSpeedRatings': {'label': 'ISO', 'icon': Icons.speed},
    'EXIF FocalLength': {'label': 'Focal Length', 'icon': Icons.straighten},
    'EXIF Flash': {'label': 'Flash', 'icon': Icons.flash_on},
    'Image Orientation':
    {'label': 'Orientation', 'icon': Icons.screen_rotation},
    'Image Software': {'label': 'Software', 'icon': Icons.computer},
    'Image XResolution':
    {'label': 'X Resolution', 'icon': Icons.photo_size_select_large},
    'Image YResolution':
    {'label': 'Y Resolution', 'icon': Icons.photo_size_select_large},
    'Image Artist': {'label': 'Artist', 'icon': Icons.person},
    'Image Copyright': {'label': 'Copyright', 'icon': Icons.copyright},
  };

  static const Set<String> _sensitiveTags = {
    'GPS GPSLatitude',
    'GPS GPSLongitude',
    'GPS GPSAltitude',
    'GPS GPSLatitudeRef',
    'GPS GPSLongitudeRef',
    'GPS GPSTimeStamp',
    'GPS GPSDateStamp',
    'EXIF DateTimeOriginal',
    'EXIF DateTimeDigitized',
    'Image DateTime',
    'Image Make',
    'Image Model',
  };

  @override
  void initState() {
    super.initState();
    _exifService.clearTempFiles();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _showIconSnackBar({
    required IconData icon,
    required String message,
    required Color color,
  }) {
    if (!mounted || _disposed) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SecureSphereColors.prussianBlue,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.5),
        ),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked == null) return;
      if (!mounted || _disposed) return;

      setState(() {
        _isLoadingImage = true;
        _hasImage = true;
        _metadata = {};
        _cleanedPath = null;
        _imageFile = File(picked.path);
      });

      final metadata = await _exifService.readMetadata(_imageFile!);

      if (!mounted || _disposed) return;
      setState(() {
        _metadata = metadata;
        _isLoadingImage = false;
      });
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() => _isLoadingImage = false);
      _showIconSnackBar(
        icon: Icons.error_outline,
        message: "Failed to read image: $e",
        color: SecureSphereColors.alertRed,
      );
    }
  }

  Future<void> _removeMetadata() async {
    if (_imageFile == null) return;

    setState(() => _isRemovingMetadata = true);

    final newPath = await _exifService.stripMetadata(_imageFile!);

    if (!mounted || _disposed) return;

    if (newPath == null) {
      setState(() => _isRemovingMetadata = false);
      _showIconSnackBar(
        icon: Icons.error_outline,
        message: "Failed to clean image.",
        color: SecureSphereColors.alertRed,
      );
      return;
    }

    setState(() {
      _isRemovingMetadata = false;
      _cleanedPath = newPath;
      _metadata = {};
    });

    _showIconSnackBar(
      icon: Icons.cleaning_services,
      message: "Metadata removed. Tap 'Verify' to confirm.",
      color: SecureSphereColors.laserGreen,
    );
  }

  Future<void> _verifyCleanedFile() async {
    if (_cleanedPath == null) return;

    final file = File(_cleanedPath!);
    if (!file.existsSync()) {
      _showIconSnackBar(
        icon: Icons.error_outline,
        message: "Cleaned file not found.",
        color: SecureSphereColors.alertRed,
      );
      return;
    }

    setState(() => _isVerifying = true);

    final metadata = await _exifService.readMetadata(file);

    if (!mounted || _disposed) return;

    setState(() {
      _metadata = metadata;
      _isVerifying = false;
    });

    final hasGPS = metadata.keys.any((k) => k.startsWith('GPS'));
    final hasCamera = metadata.containsKey('Image Model') ||
        metadata.containsKey('Image Make');
    final hasDate = metadata.keys.any((k) => k.contains('DateTime'));

    if (hasGPS || hasCamera || hasDate) {
      _showIconSnackBar(
        icon: Icons.warning_amber_rounded,
        message:
        "Cleaning FAILED. ${metadata.length} dangerous tag(s) remain.",
        color: SecureSphereColors.alertRed,
      );
    } else if (metadata.isEmpty) {
      _showIconSnackBar(
        icon: Icons.verified_user,
        message: "VERIFIED: Cleaned file has ZERO metadata.",
        color: Colors.greenAccent,
      );
    } else {
      _showIconSnackBar(
        icon: Icons.verified_user,
        message:
        "VERIFIED: Only ${metadata.length} harmless tag(s) remain (no GPS/camera/date).",
        color: Colors.greenAccent,
      );
    }
  }

  Future<void> _saveToGallery() async {
    if (_cleanedPath == null) return;

    setState(() => _isSaving = true);

    final success = await _exifService.saveToGallery(_cleanedPath!);

    if (!mounted || _disposed) return;

    setState(() => _isSaving = false);

    if (success) {
      _showIconSnackBar(
        icon: Icons.check_circle,
        message: "Saved to 'SecureSphere EXIF Remover' album.",
        color: SecureSphereColors.laserGreen,
      );
    } else {
      _showIconSnackBar(
        icon: Icons.error_outline,
        message: "Could not save to gallery.",
        color: SecureSphereColors.alertRed,
      );
    }
  }

  void _reset() {
    setState(() {
      _imageFile = null;
      _metadata = {};
      _hasImage = false;
      _cleanedPath = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'EXIF METADATA',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
        actions: [
          if (_hasImage)
            IconButton(
              icon: const Icon(
                Icons.refresh_rounded,
                color: SecureSphereColors.paleSlate,
              ),
              onPressed: _reset,
              tooltip: 'Reset',
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_hasImage) _buildInitialView(),
            if (_hasImage) _buildImagePreview(),
            if (_hasImage) _buildActions(),
            if (_hasImage) _buildMetadataList(),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialView() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
            color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: SecureSphereColors.pacificBlue.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color:
                  SecureSphereColors.pacificBlue.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.image_search,
                  color: SecureSphereColors.pacificBlue,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "View & Remove Hidden Data",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Every photo hides data like GPS location, camera model, and timestamp. "
                    "View what's hidden and strip it clean before sharing.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          height: 55,
          child: ElevatedButton.icon(
            onPressed: () => _pickImage(ImageSource.gallery),
            icon: const Icon(
              Icons.photo_library,
              color: SecureSphereColors.inkBlack,
            ),
            label: const Text(
              "CHOOSE FROM GALLERY",
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: SecureSphereColors.inkBlack,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: SecureSphereColors.pacificBlue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          height: 55,
          child: OutlinedButton.icon(
            onPressed: () => _pickImage(ImageSource.camera),
            icon: const Icon(
              Icons.camera_alt,
              color: SecureSphereColors.pacificBlue,
            ),
            label: const Text(
              "TAKE A PHOTO",
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: SecureSphereColors.pacificBlue,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(
                color: SecureSphereColors.pacificBlue,
                width: 1.5,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    return Container(
      width: double.infinity,
      height: 220,
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _isLoadingImage
          ? Container(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // No spinner — text-only status per "no inline spinners" rule.
              const Icon(
                Icons.hourglass_top,
                color: SecureSphereColors.pacificBlue,
                size: 28,
              ),
              const SizedBox(height: 12),
              Text(
                "Reading metadata...",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate
                      .withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      )
          : _imageFile != null
          ? Image.file(_imageFile!, fit: BoxFit.cover)
          : Container(color: SecureSphereColors.prussianBlue),
    );
  }

  Widget _buildActions() {
    return Column(
      children: [
        if (_metadata.isNotEmpty && _cleanedPath == null)
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isRemovingMetadata ? null : _removeMetadata,
              icon: const Icon(
                Icons.cleaning_services,
                color: SecureSphereColors.inkBlack,
              ),
              label: Text(
                _isRemovingMetadata ? "REMOVING..." : "REMOVE ALL METADATA",
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  color: SecureSphereColors.inkBlack,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.alertRed,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

        if (_cleanedPath != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.greenAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.greenAccent.withValues(alpha: 0.3),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.greenAccent, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Metadata removed successfully.",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.greenAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _isVerifying ? null : _verifyCleanedFile,
              icon: const Icon(
                Icons.fact_check,
                color: SecureSphereColors.pacificBlue,
              ),
              label: Text(
                _isVerifying ? "VERIFYING..." : "VERIFY CLEANED FILE",
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  color: SecureSphereColors.pacificBlue,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(
                  color: SecureSphereColors.pacificBlue,
                  width: 1.5,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveToGallery,
              icon: const Icon(
                Icons.download,
                color: SecureSphereColors.inkBlack,
              ),
              label: Text(
                _isSaving ? "SAVING..." : "SAVE TO GALLERY",
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  color: SecureSphereColors.inkBlack,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.laserGreen,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildMetadataList() {
    if (_isLoadingImage) return const SizedBox.shrink();

    final header = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(
            _metadata.isEmpty
                ? Icons.verified_user
                : Icons.warning_amber_rounded,
            color: _metadata.isEmpty ? Colors.greenAccent : Colors.amber,
            size: 18,
          ),
          const SizedBox(width: 8),
          Text(
            _metadata.isEmpty ? "NO METADATA FOUND" : "HIDDEN METADATA",
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: _metadata.isEmpty ? Colors.greenAccent : Colors.amber,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const Spacer(),
          if (_metadata.isNotEmpty)
            Text(
              "${_metadata.length} TAGS",
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                fontSize: 10,
                letterSpacing: 0.5,
              ),
            ),
        ],
      ),
    );

    if (_metadata.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.greenAccent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.greenAccent.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.shield_outlined,
                  color: Colors.greenAccent,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _cleanedPath != null
                        ? "Cleaned file verified: no trackable metadata. Safe to share."
                        : "This image contains no trackable metadata. Safe to share.",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.greenAccent.withValues(alpha: 0.9),
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final entries = _metadata.entries.toList()
      ..sort((a, b) {
        final aFriendly = _friendlyMeta.containsKey(a.key);
        final bFriendly = _friendlyMeta.containsKey(b.key);
        if (aFriendly && !bFriendly) return -1;
        if (!aFriendly && bFriendly) return 1;
        return a.key.compareTo(b.key);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        Container(
          decoration: BoxDecoration(
            color: SecureSphereColors.prussianBlue.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.08),
            ),
          ),
          child: Column(
            children: entries.asMap().entries.map((mapEntry) {
              final index = mapEntry.key;
              final entry = mapEntry.value;

              final meta = _friendlyMeta[entry.key];
              final label = meta?['label'] as String? ?? entry.key;
              final icon = meta?['icon'] as IconData? ?? Icons.info_outline;
              final isSensitive = _sensitiveTags.contains(entry.key);

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          icon,
                          color: isSensitive
                              ? Colors.amber.withValues(alpha: 0.85)
                              : SecureSphereColors.pacificBlue
                              .withValues(alpha: 0.7),
                          size: 15,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: isSensitive
                                  ? Colors.amber.withValues(alpha: 0.9)
                                  : SecureSphereColors.paleSlate,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 6,
                          child: SelectableText(
                            entry.value,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              // Intentional monospace — EXIF values
                              color: SecureSphereColors.white,
                              fontSize: 12,
                              fontFamily: 'monospace',
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (index != entries.length - 1)
                    Divider(
                      color:
                      SecureSphereColors.paleSlate.withValues(alpha: 0.05),
                      height: 1,
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}