import 'package:flutter/material.dart';
import 'package:secure_sphere/screens/splash_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';
import '/database/database_helper.dart'; // Adjust path
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart'; // 👈 ADD THIS IMPORT

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // ✅ ADD THIS: Clear all temporary files and caches on startup
  await _clearCacheAndTempFiles();

  // ❌ DO NOT UNCOMMENT THIS: It deletes the user's vault and login
  // await DatabaseHelper.instance.deleteDatabase();

  runApp(const MyApp());
}

// ✅ ADD THIS FUNCTION: Aggressively deletes cached files to prevent 110MB bloat
Future<void> _clearCacheAndTempFiles() async {
  try {
    // 1. Clear Flutter's temp directory (where EXIF images were saved)
    final tempDir = await getTemporaryDirectory();
    if (tempDir.existsSync()) {
      for (final file in tempDir.listSync()) {
        try {
          file.deleteSync(recursive: true);
        } catch (_) {}
      }
    }

    // 2. Clear Android's internal cache directory
    final cacheDir = await getApplicationCacheDirectory();
    if (cacheDir.existsSync()) {
      for (final file in cacheDir.listSync()) {
        try {
          file.deleteSync(recursive: true);
        } catch (_) {}
      }
    }
  } catch (e) {
    debugPrint("Cache clear error: $e");
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Secure Sphere',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const SplashScreen(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold();
  }
}