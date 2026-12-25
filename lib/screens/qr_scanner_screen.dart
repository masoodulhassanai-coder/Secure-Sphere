import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/custom_colors.dart';
import '../widgets/custom_loader.dart';
import '../widgets/smooth_page_route.dart';
import 'qr_result_screen.dart';
import '../services/qr_api_service.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
    formats: const [
      BarcodeFormat.qrCode,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
    ],
  );

  final QrApiService _apiService = QrApiService();
  final ImagePicker _picker = ImagePicker();

  late AnimationController _animationController;
  bool _isProcessing = false;
  bool _isTorchOn = false;

  final double _boxWidth = 280;
  final double _boxHeight = 220;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _controller.stop();
    _controller.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _disposed || _isProcessing) return;
    if (state == AppLifecycleState.resumed) {
      _controller.start();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller.stop();
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isProcessing) return;
    _isProcessing = true;
    _controller.stop();

    try {
      final XFile? image =
      await _picker.pickImage(source: ImageSource.gallery);
      if (!mounted || _disposed) {
        _isProcessing = false;
        return;
      }

      if (image == null) {
        setState(() => _isProcessing = false);
        _controller.start();
        return;
      }

      setState(() {});

      final BarcodeCapture? capture =
      await _controller.analyzeImage(image.path);
      if (!mounted || _disposed) return;

      if (capture != null && capture.barcodes.isNotEmpty) {
        await _processScannedCode(capture.barcodes.first.rawValue);
      } else {
        setState(() => _isProcessing = false);
        _controller.start();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No barcode or QR found.',
              style: TextStyle(fontFamily: 'Orbitron'),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() => _isProcessing = false);
      _controller.start();
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    _isProcessing = true;
    _processScannedCode(barcodes.first.rawValue);
  }

  Future<void> _processScannedCode(String? code) async {
    if (code == null) {
      if (mounted && !_disposed) setState(() => _isProcessing = false);
      return;
    }

    if (mounted && !_disposed) setState(() => _isProcessing = true);
    _controller.stop();

    String resultType = "safe";
    String qrCategory = "text";
    String effectiveData = code;

    try {
      final normalized = QrApiService.normalizeUrl(code);
      final lower = code.toLowerCase();
      final isNumeric = RegExp(r'^[0-9]+$').hasMatch(code);

      // Recognize common scheme-based payloads even if malformed
      final looksLikeUrl = normalized != null &&
          (lower.startsWith('http://') ||
              lower.startsWith('https://') ||
              lower.startsWith('http:/') ||
              lower.startsWith('https:/') ||
              code.startsWith('//'));

      if (isNumeric) {
        qrCategory = "product";
        resultType = "product_code";
      } else if (looksLikeUrl) {
        qrCategory = "url";
        effectiveData = normalized!;
        resultType = await _apiService.checkUrlSafetyCombined(normalized);
        if (!mounted || _disposed) return;
      } else if (lower.startsWith('wifi:')) {
        qrCategory = "wifi";
        resultType = "wifi_config";
      } else if (lower.startsWith('upi://') || lower.startsWith('bitcoin:')) {
        qrCategory = "payment";
        resultType = "payment_code";
      } else if (lower.startsWith('begin:vcard') ||
          lower.startsWith('mecard:')) {
        qrCategory = "contact";
        resultType = "contact_card";
      } else if (lower.startsWith('mailto:') ||
          lower.startsWith('tel:') ||
          lower.startsWith('sms:')) {
        qrCategory = "communication";
        resultType = "communication_data";
      } else {
        qrCategory = "text";
        resultType = "plain_text";
      }
    } catch (e) {
      if (!mounted || _disposed) return;
      setState(() => _isProcessing = false);
      _controller.start();
      return;
    }

    if (!mounted || _disposed) return;

    Navigator.pushReplacement(
      context,
      SmoothPageRoute(
        builder: (context) => QrResultScreen(
          scannedData: effectiveData,
          resultType: resultType,
          category: qrCategory,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'SCAN CODE',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 18,
            color: SecureSphereColors.white,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: SecureSphereColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isTorchOn ? Icons.flash_on : Icons.flash_off,
              color: _isTorchOn
                  ? SecureSphereColors.laserGreen
                  : SecureSphereColors.white,
            ),
            onPressed: () async {
              await _controller.toggleTorch();
              if (!mounted || _disposed) return;
              setState(() => _isTorchOn = !_isTorchOn);
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.flip_camera_ios,
              color: SecureSphereColors.white,
            ),
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _isProcessing
            ? const CustomLoader(
          key: ValueKey('qr-processing'),
          state: LoaderState.loading,
        )
            : _buildScannerView(),
      ),
    );
  }

  Widget _buildScannerView() {
    return Stack(
      key: const ValueKey('qr-scanner-view'),
      children: [
        MobileScanner(controller: _controller, onDetect: _onDetect),

        ColorFiltered(
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.7),
            BlendMode.srcOut,
          ),
          child: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: Colors.black,
                  backgroundBlendMode: BlendMode.dstOut,
                ),
              ),
              Center(
                child: Container(
                  width: _boxWidth,
                  height: _boxHeight,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ],
          ),
        ),

        Center(
          child: SizedBox(
            width: _boxWidth,
            height: _boxHeight,
            child: Stack(
              children: [
                AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, child) {
                    return Positioned(
                      top: _animationController.value * (_boxHeight - 10),
                      left: 10,
                      right: 10,
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          color: SecureSphereColors.laserGreen,
                          boxShadow: [
                            BoxShadow(
                              color: SecureSphereColors.laserGreen
                                  .withValues(alpha: 0.8),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                _buildCorner(
                  Alignment.topLeft,
                  const BorderRadius.only(topLeft: Radius.circular(24)),
                ),
                _buildCorner(
                  Alignment.topRight,
                  const BorderRadius.only(topRight: Radius.circular(24)),
                ),
                _buildCorner(
                  Alignment.bottomLeft,
                  const BorderRadius.only(bottomLeft: Radius.circular(24)),
                ),
                _buildCorner(
                  Alignment.bottomRight,
                  const BorderRadius.only(bottomRight: Radius.circular(24)),
                ),
              ],
            ),
          ),
        ),

        Positioned(
          top: MediaQuery.of(context).size.height * 0.22,
          left: 0,
          right: 0,
          child: const Text(
            'Align the code within the frame',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),

        Positioned(
          bottom: 40,
          left: 24,
          right: 24,
          child: GestureDetector(
            onTap: _pickFromGallery,
            child: Container(
              height: 60,
              decoration: BoxDecoration(
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: SecureSphereColors.pacificBlue.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.2),
                    blurRadius: 15,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: SecureSphereColors.pacificBlue
                          .withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_library,
                      color: SecureSphereColors.pacificBlue,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    'BROWSE FROM GALLERY',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCorner(Alignment alignment, BorderRadius radius) {
    return Align(
      alignment: alignment,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          border: Border(
            top: alignment == Alignment.topLeft ||
                alignment == Alignment.topRight
                ? const BorderSide(
                color: SecureSphereColors.laserGreen, width: 4)
                : BorderSide.none,
            bottom: alignment == Alignment.bottomLeft ||
                alignment == Alignment.bottomRight
                ? const BorderSide(
                color: SecureSphereColors.laserGreen, width: 4)
                : BorderSide.none,
            left: alignment == Alignment.topLeft ||
                alignment == Alignment.bottomLeft
                ? const BorderSide(
                color: SecureSphereColors.laserGreen, width: 4)
                : BorderSide.none,
            right: alignment == Alignment.topRight ||
                alignment == Alignment.bottomRight
                ? const BorderSide(
                color: SecureSphereColors.laserGreen, width: 4)
                : BorderSide.none,
          ),
          borderRadius: radius,
        ),
      ),
    );
  }
}