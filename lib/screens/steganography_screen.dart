import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:steganograph/steganograph.dart';
import 'package:gal/gal.dart';
import '../theme/custom_colors.dart';
import '../widgets/custom_alert.dart';

class SteganographyScreen extends StatefulWidget {
  const SteganographyScreen({super.key});

  @override
  State<SteganographyScreen> createState() => _SteganographyScreenState();
}

class _SteganographyScreenState extends State<SteganographyScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _picker = ImagePicker();

  File? _coverImage;
  final _messageController = TextEditingController();
  bool _isEncoding = false;
  File? _encodedImage;

  bool _appendMode = true;

  File? _imageToDecode;
  bool _isDecoding = false;
  String? _decodedMessage;

  int _requestId = 0;
  bool _disposed = false;

  static const String _separator = '\n\n---SECURE-SPHERE-SPLIT---\n\n';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _tabController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (!mounted || _disposed) return;
    if (picked != null) {
      setState(() {
        _coverImage = File(picked.path);
        _encodedImage = null;
      });
    }
  }

  Future<void> _encodeMessage() async {
    if (_coverImage == null) {
      CustomAlert.show(context,
          message: "Please select a cover image.", type: 'warning');
      return;
    }
    if (_messageController.text.isEmpty) {
      CustomAlert.show(context,
          message: "Please enter a secret message.", type: 'warning');
      return;
    }

    final runId = ++_requestId;
    setState(() => _isEncoding = true);

    try {
      String finalMessage = _messageController.text;
      bool hadPreviousMessage = false;
      String? existingMessage;

      try {
        existingMessage = await Steganograph.uncloak(_coverImage!);
        if (!mounted || _disposed || runId != _requestId) return;
        if (existingMessage != null && existingMessage.trim().isNotEmpty) {
          hadPreviousMessage = true;
        }
      } catch (_) {}

      if (_appendMode && hadPreviousMessage) {
        finalMessage =
        '$existingMessage$_separator${_messageController.text}';
      }

      if (!_appendMode && hadPreviousMessage) {
        final proceed = await _showOverwriteWarning();
        if (!mounted || _disposed || runId != _requestId) return;
        if (!proceed) {
          setState(() => _isEncoding = false);
          return;
        }
      }

      final outputDir = await getApplicationDocumentsDirectory();
      if (!mounted || _disposed || runId != _requestId) return;

      final outputPath = p.join(
        outputDir.path,
        'stego_${DateTime.now().millisecondsSinceEpoch}.png',
      );

      final File? result = await Steganograph.cloak(
        image: _coverImage!,
        message: finalMessage,
        outputFilePath: outputPath,
      );

      if (!mounted || _disposed || runId != _requestId) return;

      if (result == null) {
        setState(() => _isEncoding = false);
        CustomAlert.show(
          context,
          message:
          "Failed to encode. Try a smaller message or a larger image.",
          type: 'error',
        );
        return;
      }

      // Try to save to gallery, capture success explicitly
      bool savedToGallery = false;
      try {
        await Gal.putImage(
          result.path,
          album: 'Steganography Secure Sphere',
        );
        savedToGallery = true;
      } catch (e) {
        debugPrint("Gallery save failed: $e");
      }

      if (!mounted || _disposed || runId != _requestId) return;

      setState(() {
        _encodedImage = result;
        _isEncoding = false;
        if (!_appendMode) _messageController.clear();
      });

      // Different message for gallery success vs failure
      final String msg;
      final String alertType;
      if (!savedToGallery) {
        msg =
        "Message hidden, but could not save to gallery. Use the preview below to save it manually.";
        alertType = 'warning';
      } else {
        msg = _appendMode && hadPreviousMessage
            ? "New text appended. Both messages saved to gallery!"
            : (hadPreviousMessage
            ? "Message replaced. Old message was overwritten."
            : "Message hidden and saved to gallery!");
        alertType = 'success';
      }
      CustomAlert.show(context, message: msg, type: alertType);
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() => _isEncoding = false);
      CustomAlert.show(context,
          message: "Error: ${e.toString()}", type: 'error');
    }
  }

  Future<bool> _showOverwriteWarning() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SecureSphereColors.prussianBlue,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 24),
            SizedBox(width: 8),
            Text(
              'Overwrite Message?',
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'Orbitron',
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: const Text(
          "This image already contains a hidden message. Continuing will REPLACE the old message with your new one.\n\nTo keep both, cancel and turn on 'Append to Existing Message'.",
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: Colors.white70,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'OVERWRITE',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: Colors.redAccent,
              ),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _pickImageToDecode() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (!mounted || _disposed) return;
    if (picked != null) {
      setState(() {
        _imageToDecode = File(picked.path);
        _decodedMessage = null;
      });
    }
  }

  Future<void> _decodeMessage() async {
    if (_imageToDecode == null) {
      CustomAlert.show(context,
          message: "Please select an image.", type: 'warning');
      return;
    }

    final runId = ++_requestId;
    setState(() => _isDecoding = true);

    try {
      final message = await Steganograph.uncloak(_imageToDecode!);
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() {
        _decodedMessage = message ?? "No hidden message found.";
        _isDecoding = false;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      setState(() {
        _decodedMessage = "No hidden message found.";
        _isDecoding = false;
      });
    }
  }

  Future<void> _copyDecodedMessage() async {
    if (_decodedMessage == null) return;
    await Clipboard.setData(ClipboardData(text: _decodedMessage!));
    if (!mounted || _disposed) return;
    CustomAlert.show(context, message: "Message copied!", type: 'success');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'STEGANOGRAPHY',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: SecureSphereColors.pacificBlue,
          labelColor: SecureSphereColors.pacificBlue,
          unselectedLabelColor: SecureSphereColors.paleSlate,
          labelStyle: const TextStyle(
            fontFamily: 'Orbitron',
            fontWeight: FontWeight.bold,
            fontSize: 12,
            letterSpacing: 1.0,
          ),
          tabs: const [
            Tab(text: 'HIDE', icon: Icon(Icons.visibility_off, size: 18)),
            Tab(text: 'READ', icon: Icon(Icons.visibility, size: 18)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildEncodeTab(),
          _buildDecodeTab(),
        ],
      ),
    );
  }

  Widget _buildEncodeTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SecureSphereColors.pacificBlue.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.visibility_off,
                    color: SecureSphereColors.pacificBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Hide a secret message inside an image. The image looks identical to the human eye.',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: Colors.amber, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SHARING HINT',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: Colors.amber,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'When sending the hidden image via WhatsApp, use "Send as Document" (not "Photo"). '
                            'Sending as a photo will compress the image and destroy the hidden message. '
                            'The receiver needs this app to read it.',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: Colors.amber.withValues(alpha: 0.9),
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _appendMode
                    ? SecureSphereColors.pacificBlue.withValues(alpha: 0.4)
                    : SecureSphereColors.paleSlate.withValues(alpha: 0.1),
              ),
            ),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: const Text(
                'Append to Existing Message',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                _appendMode
                    ? 'New text will be added below the existing message'
                    : 'New text will replace any existing message',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 10,
                ),
              ),
              activeThumbColor: SecureSphereColors.inkBlack,
              activeTrackColor: SecureSphereColors.pacificBlue,
              value: _appendMode,
              onChanged: _isEncoding
                  ? null
                  : (v) => setState(() => _appendMode = v),
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'COVER IMAGE',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickCoverImage,
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
                ),
              ),
              child: _coverImage != null
                  ? ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Image.file(_coverImage!, fit: BoxFit.cover),
              )
                  : const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate,
                    color: SecureSphereColors.pacificBlue,
                    size: 40,
                  ),
                  SizedBox(height: 8),
                  Text(
                    "Select Cover Image",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'SECRET MESSAGE',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                "${_messageController.text.length} chars",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _messageController,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
            ),
            decoration: InputDecoration(
              hintText: _appendMode
                  ? 'This text will be added below the existing message...'
                  : 'Enter your secret message here...',
              hintStyle: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
              ),
              filled: true,
              fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              contentPadding: const EdgeInsets.all(14),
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
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isEncoding ? null : _encodeMessage,
              icon: Icon(
                _appendMode ? Icons.add : Icons.lock,
                color: Colors.black,
              ),
              label: Text(
                _isEncoding
                    ? 'HIDING...'
                    : (_appendMode ? 'APPEND MESSAGE' : 'HIDE MESSAGE'),
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black,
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

          if (_encodedImage != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.greenAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.greenAccent.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle,
                          color: Colors.greenAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _appendMode
                              ? "Message Appended Successfully"
                              : "Message Hidden Successfully",
                          style: const TextStyle(
                            fontFamily: 'Orbitron',
                            color: Colors.greenAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(_encodedImage!),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.photo_library,
                            color: Colors.greenAccent, size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Saved to Gallery → Album: 'Steganography Secure Sphere'",
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: Colors.greenAccent,
                              fontSize: 11,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.amber.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.amber,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Share as a Document/File on WhatsApp — sending as a Photo will break the hidden message.',
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: Colors.amber.withValues(alpha: 0.9),
                              fontSize: 10,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Private copy: ${p.basename(_encodedImage!.path)}",
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDecodeTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SecureSphereColors.pacificBlue.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.visibility,
                    color: SecureSphereColors.pacificBlue,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Select an image to reveal any hidden messages inside it.',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: Colors.amber, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Only images sent as Documents work. If it was sent as a Photo on WhatsApp, the hidden message was destroyed by compression.',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.amber.withValues(alpha: 0.9),
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'IMAGE WITH HIDDEN MESSAGE',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickImageToDecode,
            child: Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
                ),
              ),
              child: _imageToDecode != null
                  ? ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Image.file(_imageToDecode!, fit: BoxFit.cover),
              )
                  : const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.image,
                    color: SecureSphereColors.pacificBlue,
                    size: 40,
                  ),
                  SizedBox(height: 8),
                  Text(
                    "Select Image to Decode",
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isDecoding ? null : _decodeMessage,
              icon: const Icon(Icons.search, color: Colors.black),
              label: Text(
                _isDecoding ? 'SEARCHING...' : 'REVEAL MESSAGE',
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.black,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.laserGreen,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),

          if (_decodedMessage != null) ...[
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SecureSphereColors.inkBlack,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.message,
                        color: SecureSphereColors.pacificBlue,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          "HIDDEN MESSAGE",
                          style: TextStyle(
                            fontFamily: 'Orbitron',
                            color: SecureSphereColors.paleSlate,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.copy,
                          color: SecureSphereColors.pacificBlue,
                          size: 16,
                        ),
                        onPressed: _copyDecodedMessage,
                        tooltip: 'Copy message',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    _decodedMessage!,
                    style: const TextStyle(
                      color: SecureSphereColors.white,
                      fontSize: 15,
                      fontFamily: 'monospace',
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}