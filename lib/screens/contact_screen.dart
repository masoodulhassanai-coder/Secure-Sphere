import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/custom_colors.dart';
import '../widgets/custom_alert.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  // 🔧 CHANGE THIS TO YOUR REAL EMAIL
  static const String supportEmail = 'masoodulhassanai@gmail.com';

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _messageController = TextEditingController();

  String _selectedTopic = 'General Question';
  bool _isSending = false;

  final List<String> _topics = [
    'General Question',
    'Bug Report',
    'Feature Request',
    'Security Concern',
    'Business Inquiry',
    'Other',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isSending) return;

    setState(() => _isSending = true);

    final name = _nameController.text.trim();
    final userEmail = _emailController.text.trim();
    final message = _messageController.text.trim();

    final subject = '[Secure Sphere] $_selectedTopic - from $name';
    final body =
        'Hi Secure Sphere Team,\n\n'
        '$message\n\n'
        '---\n'
        'From: $name\n'
        'Email: $userEmail\n'
        'Topic: $_selectedTopic\n'
        'Sent from Secure Sphere App\n';

    // FIX CT3: build query via `queryParameters` so `&` / `=` in the body
    // are encoded exactly once (not double-encoded).
    final mailUri = Uri(
      scheme: 'mailto',
      path: ContactScreen.supportEmail,
      queryParameters: {
        'subject': subject,
        'body': body,
      },
    );

    try {
      // FIX CT5: 5-second timeout so _isSending can't hang forever.
      final canLaunch =
      await canLaunchUrl(mailUri).timeout(const Duration(seconds: 5));
      if (canLaunch) {
        await launchUrl(mailUri);
        if (!mounted) return;
        setState(() => _isSending = false);
        _showSuccessAndClear();
        return;
      }
      throw Exception("No email app available");
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);

      final clipboardText = 'To: ${ContactScreen.supportEmail}\n'
          'Subject: [Secure Sphere] $_selectedTopic - from $name\n\n'
          '$message\n\n'
          '---\n'
          'From: $name ($userEmail)\n';

      await Clipboard.setData(ClipboardData(text: clipboardText));
      if (!mounted) return;
      _showFallbackDialog();
    }
  }
  void _showSuccessAndClear() {
    _nameController.clear();
    _emailController.clear();
    _messageController.clear();
    setState(() => _selectedTopic = 'General Question');

    CustomAlert.show(
      context,
      message: "Email app opened. Please tap Send to deliver your message.",
      type: 'success',
    );
  }

  void _showFallbackDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SecureSphereColors.prussianBlue,
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.greenAccent, size: 22),
            SizedBox(width: 8),
            Text(
              'Message Copied',
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'Orbitron',
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'No email app found on your device. The full message has been copied to your clipboard.',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: SecureSphereColors.inkBlack,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'To: ${ContactScreen.supportEmail}',
                    style: const TextStyle(
                      color: Colors.cyanAccent,
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paste it into Gmail, WhatsApp, or any messaging app.',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'GOT IT',
              style: TextStyle(
                fontFamily: 'Orbitron',
                color: SecureSphereColors.pacificBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyEmail() async {
    await Clipboard.setData(
      const ClipboardData(text: ContactScreen.supportEmail),
    );
    if (!mounted) return;
    CustomAlert.show(
      context,
      message: "Email copied to clipboard!",
      type: 'success',
    );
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
          'CONTACT US',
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
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: SecureSphereColors.pacificBlue
                            .withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.support_agent,
                        color: SecureSphereColors.pacificBlue,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Get in Touch',
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Have a question, found a bug, or want to suggest a feature? We\'d love to hear from you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Orbitron',
                        color: SecureSphereColors.paleSlate
                            .withValues(alpha: 0.85),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              _buildEmailRow(),

              const SizedBox(height: 24),

              _buildSectionLabel('YOUR NAME'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _nameController,
                hint: 'Enter your name',
                icon: Icons.person_outline,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter your name';
                  }
                  if (v.trim().length < 2) {
                    return 'Name must be at least 2 characters';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              _buildSectionLabel('YOUR EMAIL'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _emailController,
                hint: 'you@example.com',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter your email';
                  }
                  final emailRegex =
                  RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                  if (!emailRegex.hasMatch(v.trim())) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              _buildSectionLabel('TOPIC'),
              const SizedBox(height: 8),
              _buildTopicDropdown(),

              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildSectionLabel('MESSAGE'),
                  Text(
                    '${_messageController.text.length} / 1000',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.6),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildTextField(
                controller: _messageController,
                hint: 'Describe your question, bug, or feedback...',
                icon: Icons.message_outlined,
                maxLines: 8,
                maxLength: 1000,
                showCounter: false,
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Please enter a message';
                  }
                  if (v.trim().length < 10) {
                    return 'Message must be at least 10 characters';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: _isSending ? null : _sendMessage,
                  icon: const Icon(Icons.send, color: Colors.black),
                  label: Text(
                    _isSending ? 'OPENING EMAIL...' : 'SEND MESSAGE',
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Colors.black,
                      letterSpacing: 1.0,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SecureSphereColors.pacificBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              Center(
                child: Text(
                  'Average response time: 24-48 hours',
                  style: TextStyle(
                    fontFamily: 'Orbitron',
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmailRow() {
    return InkWell(
      onTap: _copyEmail,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: SecureSphereColors.pacificBlue.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: SecureSphereColors.pacificBlue.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: SecureSphereColors.pacificBlue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.mail_outline,
                color: SecureSphereColors.pacificBlue,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DIRECT EMAIL',
                    style: TextStyle(
                      fontFamily: 'Orbitron',
                      color: SecureSphereColors.paleSlate
                          .withValues(alpha: 0.7),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ContactScreen.supportEmail,
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.copy,
              color: SecureSphereColors.paleSlate,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontFamily: 'Orbitron',
        color: SecureSphereColors.paleSlate,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    int? maxLength,
    bool showCounter = true,
    Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      onChanged: onChanged,
      style: const TextStyle(
        fontFamily: 'Orbitron',
        color: Colors.white,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.4),
          fontSize: 13,
        ),
        prefixIcon: Icon(
          icon,
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.7),
          size: 20,
        ),
        filled: true,
        fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
        contentPadding: const EdgeInsets.all(14),
        counterText: showCounter ? null : '',
        counterStyle: TextStyle(
          fontFamily: 'Orbitron',
          color: SecureSphereColors.paleSlate.withValues(alpha: 0.6),
          fontSize: 10,
        ),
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildTopicDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedTopic,
          isExpanded: true,
          dropdownColor: SecureSphereColors.prussianBlue,
          icon: const Icon(
            Icons.arrow_drop_down,
            color: SecureSphereColors.paleSlate,
          ),
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: Colors.white,
            fontSize: 13,
          ),
          items: _topics.map((topic) {
            return DropdownMenuItem<String>(
              value: topic,
              child: Row(
                children: [
                  Icon(
                    _getTopicIcon(topic),
                    color: SecureSphereColors.pacificBlue,
                    size: 16,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    topic,
                    style: const TextStyle(fontFamily: 'Orbitron'),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _selectedTopic = value);
            }
          },
        ),
      ),
    );
  }

  IconData _getTopicIcon(String topic) {
    switch (topic) {
      case 'Bug Report':
        return Icons.bug_report_outlined;
      case 'Feature Request':
        return Icons.lightbulb_outline;
      case 'Security Concern':
        return Icons.security_outlined;
      case 'Business Inquiry':
        return Icons.business_center_outlined;
      case 'Other':
        return Icons.more_horiz;
      default:
        return Icons.help_outline;
    }
  }
}