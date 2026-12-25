import 'package:flutter/material.dart';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:secure_sphere/screens/about_screen.dart';
import 'package:secure_sphere/screens/contact_screen.dart';
import 'package:secure_sphere/screens/cve_screen.dart';
import 'package:secure_sphere/screens/device_audit_screen.dart';
import 'package:secure_sphere/screens/exif_tool_screen.dart';
import 'package:secure_sphere/screens/file_hash_screen.dart';
import 'package:secure_sphere/screens/hash_screen.dart';
import 'package:secure_sphere/screens/secure_notes_screen.dart';
import 'package:secure_sphere/screens/web_security_screen.dart';
import '../theme/custom_colors.dart';
import '../repository/user.dart';
import '../models/user.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';
import '../widgets/smooth_page_route.dart';
import '../services/biometric_service.dart';
import 'login_screen.dart';
import 'edit_profile_screen.dart';
import 'change_password_screen.dart';
import 'qr_scanner_screen.dart';
import 'url_scanner_screen.dart';
import 'email_check_screen.dart';
import 'password_check_screen.dart';
import 'ip_check_screen.dart';
import 'vault_screen.dart';
import 'url_expander_screen.dart';
import 'jwt_decoder_screen.dart';
import 'port_scanner_screen.dart';
import 'ssl_checker_screen.dart';
import 'vpn_leak_screen.dart';
import 'steganography_screen.dart';
import 'crypto_home_screen.dart';

class DashboardScreen extends StatefulWidget {
  /// Optional welcome message shown as a snackbar after the first frame.
  /// Passed from LoginScreen on successful login / biometric auth.
  final String? welcomeMessage;

  const DashboardScreen({super.key, this.welcomeMessage});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _userRepository = UserRepository();
  final _biometricService = BiometricService();

  UserModel? _user;
  bool _isLoading = true;
  bool _isBiometricEnabled = false;
  String? _loadError;

  int _loadId = 0;
  bool _disposed = false;

  final List<Map<String, dynamic>> _tools = [
    {'icon': Icons.qr_code_scanner, 'title': 'Scanner', 'color': SecureSphereColors.laserGreen},
    {'icon': Icons.link, 'title': 'URL Scan', 'color': SecureSphereColors.pacificBlue},
    {'icon': Icons.email, 'title': 'Email Check', 'color': SecureSphereColors.alertRed},
    {'icon': Icons.password, 'title': 'Pass Check', 'color': Colors.teal},
    {'icon': Icons.lock, 'title': 'Vault', 'color': Colors.amber},
    {'icon': Icons.note_alt, 'title': 'Notes', 'color': Colors.pinkAccent},
    {'icon': Icons.enhanced_encryption, 'title': 'Crypto', 'color': Colors.deepPurpleAccent},
    {'icon': Icons.hide_image, 'title': 'Steganography', 'color': Colors.purpleAccent},
    {'icon': Icons.lan, 'title': 'IP Check', 'color': Colors.orangeAccent},
    {'icon': Icons.radar, 'title': 'Port Scanner', 'color': Colors.cyanAccent},
    {'icon': Icons.verified_user, 'title': 'SSL Checker', 'color': Colors.tealAccent},
    {'icon': Icons.shield_outlined, 'title': 'VPN Leak Checker', 'color': Colors.blueAccent},
    {'icon': Icons.language, 'title': 'WebSec', 'color': Colors.lightGreenAccent},
    {'icon': Icons.bug_report, 'title': 'CVE Lookup', 'color': Colors.deepOrange},
    {'icon': Icons.code, 'title': 'JWT Decoder', 'color': Colors.amberAccent},
    {'icon': Icons.link_off, 'title': 'URL Expander', 'color': Colors.lightBlueAccent},
    {'icon': Icons.tag, 'title': 'Hasher', 'color': Colors.blueGrey},
    {'icon': Icons.fingerprint, 'title': 'File Hash', 'color': Colors.purpleAccent},
    {'icon': Icons.image_search, 'title': 'EXIF Tool', 'color': Colors.tealAccent},
    {'icon': Icons.phonelink_lock, 'title': 'Device Audit', 'color': Colors.purpleAccent},
  ];

  @override
  void initState() {
    super.initState();
    _loadData();

    // ── Welcome snackbar (from LoginScreen) ──
    // Fires AFTER the first frame so the dashboard is already painted
    // and the transition has fully settled. No overlap with route anim.
    if (widget.welcomeMessage != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (messenger == null) return;

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.welcomeMessage!,
              style: const TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.inkBlack,
                fontWeight: FontWeight.bold,
              ),
            ),
            backgroundColor: SecureSphereColors.laserGreen,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _loadId++;
    super.dispose();
  }

  Future<void> _loadData() async {
    final runId = ++_loadId;
    try {
      final user = await _userRepository.getUser();
      final isBioEnabled = await _userRepository.isBiometricEnabled();

      if (!mounted || _disposed || runId != _loadId) return;

      setState(() {
        _user = user;
        _isBiometricEnabled = isBioEnabled;
        _isLoading = false;
        _loadError = null;
      });
      BiometricService.cachedBiometricEnabled = isBioEnabled;
    } catch (e) {
      if (!mounted || _disposed || runId != _loadId) return;
      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      final canUse = await _biometricService.canCheckBiometrics();
      if (!mounted || _disposed) return;
      if (!canUse) {
        CustomAlert.show(
          context,
          message: "Your device does not support biometrics.",
          type: 'warning',
        );
        return;
      }
    }

    await _userRepository.toggleBiometric(value);
    if (!mounted || _disposed) return;

    setState(() => _isBiometricEnabled = value);
    BiometricService.cachedBiometricEnabled = value;
    CustomAlert.show(
      context,
      message: value
          ? "Fingerprint Login Enabled"
          : "Fingerprint Login Disabled",
      type: 'success',
    );
  }

  Future<void> _logout() async {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      SmoothPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  String _formatLastLogin(String? lastLoginIso) {
    if (lastLoginIso == null) return 'First time login';
    try {
      final date = DateTime.parse(lastLoginIso);
      return DateFormat('MMM dd, yyyy - hh:mm a').format(date.toLocal());
    } catch (e) {
      return 'Unknown';
    }
  }

  Widget _buildProfileImage(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) {
      return const Icon(
        Icons.person,
        size: 50,
        color: SecureSphereColors.paleSlate,
      );
    }

    if (imagePath.startsWith('assets/') || !imagePath.contains('/')) {
      final assetPath =
      imagePath.startsWith('assets/') ? imagePath : 'assets/$imagePath';
      return ClipOval(
        child: Image.asset(
          assetPath,
          width: 100,
          height: 100,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const Icon(
              Icons.person,
              size: 50,
              color: SecureSphereColors.paleSlate,
            );
          },
        ),
      );
    }

    return ClipOval(
      child: Image.file(
        File(imagePath),
        width: 100,
        height: 100,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        cacheWidth: 250,
        cacheHeight: 250,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(
            Icons.person,
            size: 50,
            color: SecureSphereColors.paleSlate,
          );
        },
      ),
    );
  }

  void _openTool(BuildContext context, String title) {
    PageRoute<T> route<T>(Widget page) =>
        SmoothPageRoute<T>(builder: (context) => page);

    switch (title) {
      case 'Scanner':
        Navigator.push(context, route(const QrScannerScreen()));
        break;
      case 'URL Scan':
        Navigator.push(context, route(const UrlScannerScreen()));
        break;
      case 'Email Check':
        Navigator.push(context, route(const EmailCheckScreen()));
        break;
      case 'Pass Check':
        Navigator.push(context, route(const PasswordCheckScreen()));
        break;
      case 'IP Check':
        Navigator.push(context, route(const IpCheckScreen()));
        break;
      case 'Vault':
        Navigator.push(context, route(const VaultScreen()));
        break;
      case 'Notes':
        Navigator.push(context, route(const SecureNotesScreen()));
        break;
      case 'Hasher':
        Navigator.push(context, route(const HashScreen()));
        break;
      case 'File Hash':
        Navigator.push(context, route(const FileHashScreen()));
        break;
      case 'Device Audit':
        Navigator.push(context, route(const DeviceAuditScreen()));
        break;
      case 'CVE Lookup':
        Navigator.push(context, route(const CveScreen()));
        break;
      case 'WebSec':
        Navigator.push(context, route(const WebSecurityScreen()));
        break;
      case 'EXIF Tool':
        Navigator.push(context, route(const ExifToolScreen()));
        break;
      case 'URL Expander':
        Navigator.push(context, route(const UrlExpanderScreen()));
        break;
      case 'JWT Decoder':
        Navigator.push(context, route(const JwtDecoderScreen()));
        break;
      case 'Port Scanner':
        Navigator.push(context, route(const PortScannerScreen()));
        break;
      case 'SSL Checker':
        Navigator.push(context, route(const SslCheckerScreen()));
        break;
      case 'VPN Leak Checker':
        Navigator.push(context, route(const VpnLeakScreen()));
        break;
      case 'Steganography':
        Navigator.push(context, route(const SteganographyScreen()));
        break;
      case 'Crypto':
        Navigator.push(context, route(const CryptoHomeScreen()));
        break;
      default:
        CustomAlert.show(context, message: "Coming Soon!", type: 'info');
    }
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
        key: ValueKey('dashboard-loader'),
        state: LoaderState.loading,
      );
    }

    if (_loadError != null) {
      return CustomLoader(
        key: const ValueKey('dashboard-error'),
        state: LoaderState.error,
        errorMessage: _loadError,
        onRetry: () {
          setState(() {
            _isLoading = true;
            _loadError = null;
          });
          _loadData();
        },
      );
    }

    return _buildDashboard();
  }

  Widget _buildDashboard() {
    return Scaffold(
      key: const ValueKey('dashboard-content'),
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: SecureSphereColors.prussianBlue,
        elevation: 0,
        titleSpacing: 0,
        centerTitle: false,
        leadingWidth: 0,
        title: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 26,
                  height: 26,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.security,
                    color: SecureSphereColors.pacificBlue,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'SECURE SPHERE',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.logout,
              color: SecureSphereColors.alertRed,
              size: 22,
            ),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: SecureSphereColors.prussianBlue,
                  title: const Text(
                    'Logout',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.white,
                    ),
                  ),
                  content: const Text(
                    'Are you sure you want to log out?',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _logout();
                      },
                      child: const Text(
                        'Logout',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.alertRed,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: SecureSphereColors.prussianBlue,
                          border: Border.all(
                            color: SecureSphereColors.pacificBlue,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: SecureSphereColors.pacificBlue
                                  .withValues(alpha: 0.25),
                              blurRadius: 30,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: _buildProfileImage(_user?.profilePic),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "${_user?.username ?? 'user'}",
                        style: const TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                const Text(
                  'SECURITY TOOLS',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    int crossAxisCount = 2;
                    if (constraints.maxWidth > 600) crossAxisCount = 3;
                    if (constraints.maxWidth > 750) crossAxisCount = 4;

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _tools.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 1.1,
                      ),
                      itemBuilder: (context, index) {
                        final tool = _tools[index];
                        return _buildGlassToolCard(
                          icon: tool['icon'],
                          title: tool['title'],
                          iconColor: tool['color'],
                          onTap: () => _openTool(context, tool['title']),
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 32),

                const Text(
                  'SETTINGS',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: SecureSphereColors.prussianBlue
                        .withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildListTile(
                        icon: Icons.person_outline,
                        title: 'Edit Profile',
                        onTap: () async {
                          await Navigator.push(
                            context,
                            SmoothPageRoute(
                              builder: (context) => const EditProfileScreen(),
                            ),
                          );
                          if (!mounted) return;
                          _loadData();
                        },
                      ),
                      const Divider(
                        height: 1,
                        color: SecureSphereColors.paleSlate,
                        indent: 60,
                      ),
                      _buildListTile(
                        icon: Icons.lock_outline,
                        title: 'Change Password',
                        onTap: () async {
                          await Navigator.push(
                            context,
                            SmoothPageRoute(
                              builder: (context) =>
                              const ChangePasswordScreen(),
                            ),
                          );
                        },
                      ),
                      const Divider(
                        height: 1,
                        color: SecureSphereColors.paleSlate,
                        indent: 60,
                      ),
                      _buildListTile(
                        icon: Icons.info_outline,
                        title: 'About',
                        onTap: () {
                          Navigator.push(
                            context,
                            SmoothPageRoute(
                              builder: (context) => const AboutScreen(),
                            ),
                          );
                        },
                      ),
                      const Divider(
                        height: 1,
                        color: SecureSphereColors.paleSlate,
                        indent: 60,
                      ),
                      _buildListTile(
                        icon: Icons.support_agent,
                        title: 'Contact Us',
                        onTap: () {
                          Navigator.push(
                            context,
                            SmoothPageRoute(
                              builder: (context) => const ContactScreen(),
                            ),
                          );
                        },
                      ),
                      const Divider(
                        height: 1,
                        color: SecureSphereColors.paleSlate,
                        indent: 60,
                      ),
                      Material(
                        color: Colors.transparent,
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          secondary: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: SecureSphereColors.laserGreen
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.fingerprint,
                              color: SecureSphereColors.laserGreen,
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            'Fingerprint Login',
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.white,
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                            ),
                          ),
                          activeThumbColor: SecureSphereColors.inkBlack,
                          activeTrackColor: SecureSphereColors.laserGreen,
                          inactiveThumbColor: SecureSphereColors.paleSlate,
                          inactiveTrackColor: SecureSphereColors.inkBlack,
                          value: _isBiometricEnabled,
                          onChanged: _toggleBiometric,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SecureSphereColors.prussianBlue
                        .withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.access_time,
                        color: SecureSphereColors.paleSlate,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LAST LOGIN',
                              style: TextStyle(
                                fontFamily: 'Orbitron',
                                color: SecureSphereColors.paleSlate,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _formatLastLogin(_user?.lastLoggedIn),
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: SecureSphereColors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                Center(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.verified_user,
                            color: SecureSphereColors.laserGreen,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Secure Sphere v2.2.0',
                            style: TextStyle(
                              fontFamily: 'Orbitron',
                              color: SecureSphereColors.paleSlate
                                  .withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your data is encrypted and stored locally.',
                        style: TextStyle(
                          fontFamily: 'Orbitron',
                          color: SecureSphereColors.paleSlate
                              .withValues(alpha: 0.5),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassToolCard({
    required IconData icon,
    required String title,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: SecureSphereColors.prussianBlue.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: SecureSphereColors.paleSlate.withValues(alpha: 0.15),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 28),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: onTap,
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: SecureSphereColors.pacificBlue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: SecureSphereColors.pacificBlue,
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
            fontWeight: FontWeight.w500,
            fontSize: 15,
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: SecureSphereColors.paleSlate,
          size: 16,
        ),
      ),
    );
  }
}