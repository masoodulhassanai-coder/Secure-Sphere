import 'dart:io';
import 'package:flutter/material.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:advertising_id/advertising_id.dart';
import 'package:geolocator/geolocator.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter_jailbreak_detection/flutter_jailbreak_detection.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:disk_space_plus/disk_space_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:safe_device/safe_device.dart';
import 'package:screen_lock_checker/screen_lock_checker.dart';
import '../widgets/custom_loader.dart';

class DeviceAuditScreen extends StatefulWidget {
  const DeviceAuditScreen({super.key});

  @override
  State<DeviceAuditScreen> createState() => _DeviceAuditScreenState();
}

class _DeviceAuditScreenState extends State<DeviceAuditScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  bool _hasFatalError = false;
  String _fatalErrorMsg = "";

  late AnimationController _animationController;
  late Animation<double> _scoreAnimation;

  int _securityScore = 0;
  String _adId = "Analyzing...";
  bool _isJailbroken = false;

  bool _isDeveloperModeOn = false;
  bool _isScreenLockSecure = false;

  Position? _currentPosition;

  String _manufacturer = "Unknown";
  String _model = "Unknown";
  String _osVersion = "Unknown";
  String _securityPatch = "Unknown";
  String _architecture = "Unknown";
  String _deviceType = "Unknown";

  double _freeSpaceGB = 0.0;
  double _totalSpaceGB = 0.0;
  double _usedPercentage = 0.0;

  final Color _bgColor = const Color(0xFF070B14);
  final Color _cardColor = const Color(0xFF111827);
  final Color _primaryAccent = const Color(0xFF00E5FF);
  final Color _dangerColor = const Color(0xFFFF4C4C);
  final Color _safeColor = const Color(0xFF00E676);
  final Color _warningColor = const Color(0xFFFFB300);

  int _auditId = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _scoreAnimation = Tween<double>(begin: 0, end: 0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _safeRunAudit();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _auditId++;
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _safeRunAudit() async {
    final runId = ++_auditId;

    try {
      await _runAudit(runId).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          if (!mounted || _disposed || runId != _auditId) return;
          setState(() {
            _isLoading = false;
            _hasFatalError = true;
            _fatalErrorMsg =
            "Audit timed out. A system service is not responding.";
          });
        },
      );
    } catch (e) {
      debugPrint("FATAL AUDIT CRASH: $e");
      if (!mounted || _disposed || runId != _auditId) return;
      setState(() {
        _isLoading = false;
        _hasFatalError = true;
        _fatalErrorMsg = e.toString();
      });
    }
  }

  Future<void> _runAudit(int runId) async {
    if (!mounted || _disposed || runId != _auditId) return;
    setState(() {
      _isLoading = true;
      _hasFatalError = false;
    });
    int score = 100;

    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await deviceInfo.androidInfo;
        if (!mounted || _disposed || runId != _auditId) return;
        _manufacturer = a.manufacturer;
        _model = a.model;
        _osVersion = "Android ${a.version.release} (API ${a.version.sdkInt})";
        _securityPatch = a.version.securityPatch ?? "Unknown";
        _deviceType = "Physical Android Device";
        _architecture =
        a.supportedAbis.isNotEmpty ? a.supportedAbis.first : "Unknown";
      } else if (Platform.isIOS) {
        final i = await deviceInfo.iosInfo;
        if (!mounted || _disposed || runId != _auditId) return;
        _manufacturer = "Apple";
        _model = i.utsname.machine;
        _osVersion = "iOS ${i.systemVersion}";
        _securityPatch = "Managed by Apple";
        _architecture = "arm64";
        _deviceType = "Physical iOS Device";
      }
    } catch (e) {
      debugPrint("DeviceInfo error: $e");
    }

    if (!mounted || _disposed || runId != _auditId) return;

    try {
      final disk = DiskSpacePlus();
      final free = await disk.getFreeDiskSpace;
      final total = await disk.getTotalDiskSpace;
      if (!mounted || _disposed || runId != _auditId) return;
      if (free != null && total != null && total > 0) {
        _freeSpaceGB = free / 1024;
        _totalSpaceGB = total / 1024;
        _usedPercentage = 100 - ((_freeSpaceGB / _totalSpaceGB) * 100);
        if (_usedPercentage > 90) score -= 10;
      }
    } catch (e) {
      debugPrint("Storage error: $e");
    }

    if (!mounted || _disposed || runId != _auditId) return;

    try {
      _isJailbroken = await FlutterJailbreakDetection.jailbroken;
      if (!mounted || _disposed || runId != _auditId) return;
      if (_isJailbroken) score -= 40;
    } catch (e) {
      debugPrint("Jailbreak error: $e");
    }

    if (!mounted || _disposed || runId != _auditId) return;

    try {
      _isDeveloperModeOn = await SafeDevice.isDevelopmentModeEnable;
      if (_isDeveloperModeOn) score -= 15;
    } catch (e) {
      debugPrint("Developer mode check error: $e");
      _isDeveloperModeOn = false;
    }

    if (!mounted || _disposed || runId != _auditId) return;

    try {
      final screenLockChecker = ScreenLockChecker();
      final result = await screenLockChecker.isScreenLockEnabled();
      _isScreenLockSecure = result ?? false;
      if (!_isScreenLockSecure) score -= 20;
    } catch (e) {
      debugPrint("Screen lock check error: $e");
      _isScreenLockSecure = false;
    }

    if (!mounted || _disposed || runId != _auditId) return;

    try {
      final raw = await AdvertisingId.id();
      if (!mounted || _disposed || runId != _auditId) return;
      final parsed = raw?.toString() ?? "";
      if (parsed.isEmpty ||
          parsed.contains("Instance of") ||
          parsed == "00000000-0000-0000-0000-000000000000") {
        _adId = "Blocked/Disabled by User Settings";
      } else {
        _adId = parsed;
      }
    } catch (e) {
      _adId = "Blocked by OS Privacy Policy";
    }

    if (!mounted || _disposed || runId != _auditId) return;

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted || _disposed || runId != _auditId) return;
      if (enabled) {
        var perm = await Geolocator.checkPermission();
        if (!mounted || _disposed || runId != _auditId) return;
        if (perm == LocationPermission.denied) {
          perm = await Geolocator.requestPermission();
          if (!mounted || _disposed || runId != _auditId) return;
        }
        if (perm == LocationPermission.whileInUse ||
            perm == LocationPermission.always) {
          _currentPosition = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
          ).timeout(const Duration(seconds: 8));
          if (!mounted || _disposed || runId != _auditId) return;
          score -= 10;
        }
      } else {
        score += 5;
      }
    } catch (e) {
      debugPrint("Location error: $e");
    }

    if (!mounted || _disposed || runId != _auditId) return;
    setState(() {
      _securityScore = score.clamp(0, 100);
      _isLoading = false;
      _scoreAnimation = Tween<double>(
        begin: 0,
        end: _securityScore / 100.0,
      ).animate(
        CurvedAnimation(
          parent: _animationController,
          curve: Curves.easeOutCubic,
        ),
      );
      _animationController.forward(from: 0);
    });
  }

  Future<void> _openSettings(AppSettingsType type) async {
    try {
      await AppSettings.openAppSettings(type: type);
    } catch (e) {
      if (Platform.isAndroid) {
        try {
          await launchUrl(
            Uri.parse('intent:#Intent;action=android.settings.SETTINGS;end'),
            mode: LaunchMode.externalApplication,
          );
        } catch (_) {}
      }
    }
  }

  Future<void> _openAdSettings() async {
    try {
      await launchUrl(
        Uri.parse('https://adssettings.google.com/'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  Future<void> _openExternalMap() async {
    if (_currentPosition == null) return;
    final lat = _currentPosition!.latitude;
    final lon = _currentPosition!.longitude;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lon',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Device Audit',
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _safeRunAudit,
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const CustomLoader(
        key: ValueKey('device-audit-loader'),
        state: LoaderState.loading,
      );
    }

    if (_hasFatalError) {
      return _buildErrorScreen();
    }

    return _buildContent();
  }

  Widget _buildErrorScreen() {
    return Center(
      key: const ValueKey('device-audit-error'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, color: _dangerColor, size: 60),
            const SizedBox(height: 16),
            const Text(
              "Audit could not complete",
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _fatalErrorMsg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _primaryAccent),
              onPressed: _safeRunAudit,
              child: const Text(
                "Try Again",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: Colors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('device-audit-content'),
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDashboard(),
          const SizedBox(height: 30),

          _buildSectionHeader("Device Information", Icons.phone_android),
          _buildGlassCard(
            child: Column(
              children: [
                _buildInfoRow("Manufacturer", _manufacturer),
                _buildDivider(),
                _buildInfoRow("Model", _model),
                _buildDivider(),
                _buildInfoRow("OS Version", _osVersion),
                _buildDivider(),
                _buildInfoRow("Architecture", _architecture),
                _buildDivider(),
                _buildInfoRow("Device Type", _deviceType),
              ],
            ),
          ),
          const SizedBox(height: 24),

          _buildSectionHeader("Storage Audit", Icons.storage),
          _buildGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Used: ${_usedPercentage.toStringAsFixed(1)}%",
                      style: const TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "${_freeSpaceGB.toStringAsFixed(1)} GB Free",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color:
                        _usedPercentage > 90 ? _dangerColor : _safeColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: _usedPercentage / 100,
                    minHeight: 12,
                    backgroundColor: _cardColor,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _usedPercentage > 90
                          ? _dangerColor
                          : (_usedPercentage > 75
                          ? _warningColor
                          : _safeColor),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Total Storage: ${_totalSpaceGB.toStringAsFixed(1)} GB",
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          _buildSectionHeader("System Integrity", Icons.shield_outlined),
          _buildGlassCard(
            child: Column(
              children: [
                _buildStatusRow(
                  "Root / Jailbreak",
                  _isJailbroken ? "Compromised" : "Secure",
                  _isJailbroken ? _dangerColor : _safeColor,
                  Icons.security,
                ),
                _buildDivider(),
                _buildStatusRow(
                  "Security Patch",
                  _securityPatch,
                  _securityPatch == "Unknown" ? _warningColor : _safeColor,
                  Icons.system_update,
                ),
                _buildDivider(),
                _buildStatusRow(
                  "Screen Lock",
                  _isScreenLockSecure ? "Enabled" : "Disabled",
                  _isScreenLockSecure ? _safeColor : _dangerColor,
                  Icons.lock,
                ),
                _buildDivider(),
                _buildStatusRow(
                  "Developer Options",
                  _isDeveloperModeOn ? "Enabled (Risk)" : "Disabled",
                  _isDeveloperModeOn ? _dangerColor : _safeColor,
                  Icons.developer_mode,
                  action: _isDeveloperModeOn
                      ? () => _openSettings(AppSettingsType.developer)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          _buildSectionHeader("Privacy & Tracking", Icons.visibility_off_outlined),
          _buildGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Advertising ID (GAID)",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                    Icon(
                      Icons.ads_click,
                      color:
                      _adId.contains("Blocked") ? _safeColor : _warningColor,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  _adId,
                  style: TextStyle(
                    color: _adId.contains("Blocked")
                        ? _safeColor
                        : _primaryAccent,
                    fontFamily: 'monospace',
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: _primaryAccent.withValues(alpha: 0.1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _openAdSettings,
                    icon: Icon(Icons.open_in_new,
                        color: _primaryAccent, size: 18),
                    label: Text(
                      "Open Google Ad Settings",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: _primaryAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          _buildSectionHeader("Location Status", Icons.location_on_outlined),
          _buildLocationCard(),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return Center(
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _scoreAnimation,
            builder: (context, child) {
              final safeValue = _scoreAnimation.value.clamp(0.0, 1.0);
              return CircularPercentIndicator(
                radius: 100.0,
                lineWidth: 15.0,
                percent: safeValue,
                animation: false,
                circularStrokeCap: CircularStrokeCap.round,
                backgroundColor: _cardColor,
                progressColor: _getScoreColor(_securityScore),
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "${(safeValue * 100).toInt()}",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        color: _getScoreColor(_securityScore),
                      ),
                    ),
                    const Text(
                      "SCORE",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.white54,
                        fontSize: 12,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 15),
          Text(
            _getScoreMessage(_securityScore),
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.white70,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0, left: 4.0),
      child: Row(
        children: [
          Icon(icon, color: _primaryAccent, size: 20),
          const SizedBox(width: 8),
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: _primaryAccent,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.white54,
              fontSize: 14,
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow(
      String title,
      String status,
      Color statusColor,
      IconData icon, {
        VoidCallback? action,
      }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: statusColor, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Orbitron',
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  status,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: statusColor,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (action != null)
            IconButton(
              icon: const Icon(
                Icons.arrow_forward_ios,
                color: Colors.white54,
                size: 16,
              ),
              onPressed: action,
            ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: Colors.white.withValues(alpha: 0.05), height: 1);
  }

  Widget _buildLocationCard() {
    if (_currentPosition == null) {
      return _buildGlassCard(
        child: Row(
          children: [
            Icon(Icons.location_off, color: _safeColor),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                "Location Services are OFF or Permission Denied. This protects your privacy.",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: Colors.white70,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.my_location, color: _warningColor, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Live Location Tracked",
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "${_currentPosition!.latitude.toStringAsFixed(5)}, ${_currentPosition!.longitude.toStringAsFixed(5)}",
                      style: TextStyle(
                        color: _primaryAccent,
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _openExternalMap,
              icon: const Icon(Icons.map, color: Colors.black, size: 20),
              label: const Text(
                "OPEN IN GOOGLE MAPS",
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getScoreColor(int score) {
    if (score >= 80) return _safeColor;
    if (score >= 50) return _warningColor;
    return _dangerColor;
  }

  String _getScoreMessage(int score) {
    if (score >= 80) return "Your device is well protected.";
    if (score >= 50) return "Security risks detected. Action required.";
    return "Critical vulnerabilities found!";
  }
}