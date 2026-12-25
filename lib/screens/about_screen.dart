import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/custom_colors.dart';
import '../widgets/custom_alert.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String appVersion = '2.2.0';
  static const String developerName = 'Masood ul Hassan';
  static const String developerRole = 'Student';

  static const String contactEmail = 'masoodulhassanai@gmail.com';
  static const String privacyUrl = '';
  static const String termsUrl = '';

  static const List<Map<String, String>> _collaborators = [
    {
      'name': 'Mubeen ALi',
      'role': 'Student',
      'image': 'assets/collaborator1.png',
    },
    {
      'name': 'Mateen ALi',
      'role': 'Student',
      'image': 'assets/collaborator2.png',
    },
    {
      'name': 'Ahmad Ali',
      'role': 'Student',
      'image': 'assets/persons/Collaborator3.jpeg',
    },
    {
      'name': 'Abdullah Saeed',
      'role': 'Student',
      'image': 'assets/Collaborator4.jpeg',
    },
  ];

  Future<void> _openUrl(BuildContext context, String url) async {
    try {
      final uri = Uri.parse(url);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        if (context.mounted) {
          CustomAlert.show(context, message: "Could not open link.", type: 'error');
        }
      }
    } catch (e) {
      if (context.mounted) {
        CustomAlert.show(context, message: "Error: $e", type: 'error');
      }
    }
  }

  Future<void> _copyEmail(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: contactEmail));
    if (context.mounted) {
      CustomAlert.show(context, message: "Email copied!", type: 'success');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: SecureSphereColors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'ABOUT',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: SecureSphereColors.white,
            letterSpacing: 1.2,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const SizedBox(height: 10),

            // ==========================================
            // APP LOGO + NAME
            // ==========================================
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: SecureSphereColors.prussianBlue.withValues(alpha: 0.1),
                border: Border.all(
                  color: SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/logo.png',
                  width: 90,
                  height: 90,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.security,
                    color: SecureSphereColors.pacificBlue,
                    size: 45,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'SECURE SPHERE',
              style: TextStyle(
                fontFamily: 'Orbitron',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: SecureSphereColors.white,
                letterSpacing: 2.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Version $appVersion',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),

            const SizedBox(height: 32),

            // ==========================================
            // 1. APP INFO
            // ==========================================
            _buildSectionTitle('APP INFO'),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildSquareCard(
                    icon: Icons.bolt,
                    title: '20',
                    subtitle: 'Security Tools',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSquareCard(
                    icon: Icons.wifi,
                    title: 'Hybrid',
                    subtitle: 'Online & Offline',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildSquareCard(
                    icon: Icons.shield_outlined,
                    title: 'No Ads',
                    subtitle: 'Privacy First',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSquareCard(
                    icon: Icons.storage,
                    title: 'Local',
                    subtitle: 'Data Storage',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildSquareCard(
                    icon: Icons.code,
                    title: 'Flutter',
                    subtitle: 'Framework',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSquareCard(
                    icon: Icons.new_releases_outlined,
                    title: 'v$appVersion',
                    subtitle: 'Latest Version',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 32),

            // ==========================================
            // 2. DEVELOPER INFO
            // ==========================================
            _buildSectionTitle('DEVELOPER INFO'),
            const SizedBox(height: 12),

            Container(
              decoration: BoxDecoration(
                // 👈 FIX: Darker background, less blue
                color: SecureSphereColors.inkBlack.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        Container(
                          width: 55,
                          height: 55,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: SecureSphereColors.pacificBlue.withValues(alpha: 0.1),
                            border: Border.all(
                              color: SecureSphereColors.pacificBlue,
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/persons/developer.png', // 👈 Kept your exact path
                              width: 55,
                              height: 55,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter, // 👈 This centers the face perfectly
                              errorBuilder: (context, error, stackTrace) {
                                return const Icon(
                                  Icons.person,
                                  color: SecureSphereColors.pacificBlue,
                                  size: 30,
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                developerName,
                                style: const TextStyle(
                                  fontFamily: 'Orbitron',
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                developerRole,
                                style: const TextStyle(
                                  fontFamily: 'Orbitron',
                                  color: SecureSphereColors.pacificBlue,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Divider(color: SecureSphereColors.paleSlate.withValues(alpha: 0.05), height: 1),

                  _buildInfoLine(
                    icon: Icons.info_outline,
                    title: 'Bio',
                    subtitle: 'Cybersecurity enthusiast building practical and privacy-focused tools.',
                  ),

                  Divider(color: SecureSphereColors.paleSlate.withValues(alpha: 0.05), height: 1),

                  _buildActionLine(
                    icon: Icons.mail_outline,
                    title: 'Email',
                    subtitle: contactEmail,
                    trailingIcon: Icons.copy,
                    onTap: () => _copyEmail(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // ==========================================
            // 3. COLLABORATORS
            // ==========================================
            _buildSectionTitle('COLLABORATORS'),
            const SizedBox(height: 12),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.1,
              ),
              itemCount: _collaborators.length,
              itemBuilder: (context, index) {
                final collab = _collaborators[index];
                return _buildCollaboratorCard(
                  imagePath: collab['image']!,
                  name: collab['name']!,
                  role: collab['role']!,
                );
              },
            ),

            const SizedBox(height: 24),

            // ==========================================
            // 4. LEGAL SECTION
            // ==========================================
            if (privacyUrl.isNotEmpty || termsUrl.isNotEmpty) ...[
              _buildSectionTitle('LEGAL'),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: SecureSphereColors.inkBlack.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  children: [
                    if (privacyUrl.isNotEmpty)
                      _buildActionLine(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Privacy Policy',
                        subtitle: 'How we handle your data',
                        trailingIcon: Icons.arrow_forward_ios,
                        onTap: () => _openUrl(context, privacyUrl),
                      ),
                    if (privacyUrl.isNotEmpty && termsUrl.isNotEmpty)
                      Divider(color: SecureSphereColors.paleSlate.withValues(alpha: 0.05), height: 1),
                    if (termsUrl.isNotEmpty)
                      _buildActionLine(
                        icon: Icons.description_outlined,
                        title: 'Terms of Service',
                        subtitle: 'Rules for using the app',
                        trailingIcon: Icons.arrow_forward_ios,
                        onTap: () => _openUrl(context, termsUrl),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // ==========================================
            // FOOTER
            // ==========================================
            Text(
              'Built with Flutter',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '© 2026 Secure Sphere',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildCollaboratorCard({
    required String imagePath,
    required String name,
    required String role,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        // 👈 FIX: Darker background
        color: SecureSphereColors.inkBlack.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SecureSphereColors.pacificBlue.withValues(alpha: 0.1),
              border: Border.all(
                color: SecureSphereColors.pacificBlue,
                width: 2,
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                imagePath,
                width: 60,
                height: 60,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.person,
                    color: SecureSphereColors.pacificBlue,
                    size: 30,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            role,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.pacificBlue,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSquareCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      decoration: BoxDecoration(
        // 👈 FIX: Darker background
        color: SecureSphereColors.inkBlack.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        children: [
          // 👈 FIX: Changed icon color to paleSlate so it's not too blue
          Icon(icon, color: SecureSphereColors.paleSlate, size: 28),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoLine({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: SecureSphereColors.paleSlate, size: 20),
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
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionLine({
    required IconData icon,
    required String title,
    required String subtitle,
    required IconData trailingIcon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
        child: Row(
          children: [
            Icon(icon, color: SecureSphereColors.paleSlate, size: 20),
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
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              trailingIcon,
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}