import 'package:local_auth/local_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';

class BiometricService {
  static final BiometricService _instance = BiometricService._internal();
  factory BiometricService() => _instance;
  BiometricService._internal();

  final LocalAuthentication _auth = LocalAuthentication();

  // 👇 CACHE: populated by splash, read by login (avoids lag)
  static bool? cachedBiometricEnabled;

  Future<bool> canCheckBiometrics() async {
    // Return false on Linux (no biometric support)
    if (Platform.isLinux) {
      debugPrint("Biometrics not supported on Linux.");
      return false;
    }

    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      final bool isDeviceSupported = await _auth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } on PlatformException catch (e) {
      debugPrint("Error checking biometrics: $e");
      return false;
    }
  }

  Future<bool> authenticateUser() async {
    // Return false on Linux
    if (Platform.isLinux) {
      debugPrint("Biometrics not supported on Linux.");
      return false;
    }

    try {
      return await _auth.authenticate(
        localizedReason: 'Scan your fingerprint to access Secure Sphere',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException catch (e) {
      debugPrint("Error during biometric authentication: $e");
      return false;
    }
  }
}