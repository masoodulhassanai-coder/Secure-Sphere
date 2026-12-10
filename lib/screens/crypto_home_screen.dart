import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import 'text_encryption_screen.dart';
import 'rsa_key_manager_screen.dart';
import 'contacts_screen.dart';

class CryptoHomeScreen extends StatefulWidget {
  const CryptoHomeScreen({super.key});

  @override
  State<CryptoHomeScreen> createState() => _CryptoHomeScreenState();
}

class _CryptoHomeScreenState extends State<CryptoHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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
          icon: const Icon(
            Icons.arrow_back,
            color: SecureSphereColors.white,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'CRYPTO',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 16,
            color: SecureSphereColors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.1),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: SecureSphereColors.pacificBlue,
                borderRadius: BorderRadius.circular(9),
                boxShadow: [
                  BoxShadow(
                    color: SecureSphereColors.pacificBlue
                        .withValues(alpha: 0.3),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: SecureSphereColors.inkBlack,
              unselectedLabelColor: SecureSphereColors.paleSlate,
              labelStyle: const TextStyle(
                fontFamily: 'Orbitron',
                fontWeight: FontWeight.bold,
                fontSize: 11,
                letterSpacing: 0.5,
              ),
              unselectedLabelStyle: const TextStyle(
                fontFamily: 'Orbitron',
                fontWeight: FontWeight.w500,
                fontSize: 11,
                letterSpacing: 0.5,
              ),
              labelPadding: EdgeInsets.zero,
              tabs: const [
                Tab(height: 44, text: 'ENCRYPT'),
                Tab(height: 44, text: 'MY KEYS'),
                Tab(height: 44, text: 'CONTACTS'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const BouncingScrollPhysics(),
        children: const [
          TextEncryptionScreen(embedded: true),
          RsaKeyManagerScreen(embedded: true),
          ContactsScreen(),
        ],
      ),
    );
  }
}