import 'dart:convert';
import 'dart:math' show Random;
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart'; // Added for compute()
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

class EncryptionService {
  static final _storage = const FlutterSecureStorage();

  static const String _saltKey = 'vault_kdf_salt';
  static const String _legacyKeyKey = 'vault_aes_key';
  static const String _newMarker = 'v2:';
  static const int _pbkdf2Iterations = 100000;
  static const int _keyLen = 32;

  static enc.Key? _sessionKey;
  static enc.Key? _legacyKeyCache;

  static Future<void> setMasterPin(String pin) async {
    final salt = await _getOrCreateSalt();

    // Offload PBKDF2 to a background isolate to prevent UI freeze
    final derivedBytes = await compute(
        deriveKeyInBackground,
        [pin, base64Encode(salt)]
    );

    _sessionKey = enc.Key(derivedBytes);
  }

  static bool get hasSessionKey => _sessionKey != null;

  static void clearSession() {
    _sessionKey = null;
    _legacyKeyCache = null;
  }

  static Future<Uint8List> _getOrCreateSalt() async {
    final existing = await _storage.read(key: _saltKey);
    if (existing != null) return base64Decode(existing);
    final salt = _randomBytes(32);
    await _storage.write(key: _saltKey, value: base64Encode(salt));
    return salt;
  }

  static Future<enc.Key?> _getLegacyKey() async {
    if (_legacyKeyCache != null) return _legacyKeyCache!;
    final keyB64 = await _storage.read(key: _legacyKeyKey);
    if (keyB64 == null) return null;
    _legacyKeyCache = enc.Key.fromBase64(keyB64);
    return _legacyKeyCache;
  }

  static Future<bool> hasLegacyKey() async {
    return (await _storage.read(key: _legacyKeyKey)) != null;
  }

  static Future<void> purgeLegacyKey() async {
    await _storage.delete(key: _legacyKeyKey);
    _legacyKeyCache = null;
  }

  static Future<String> encrypt(String plainText) async {
    if (plainText.isEmpty) return "";
    final key = _sessionKey;
    if (key == null) {
      throw StateError(
        'EncryptionService: session key not set. '
            'Call setMasterPin(pin) after PIN verification.',
      );
    }
    try {
      final iv = enc.IV.fromSecureRandom(16);
      final encrypter = enc.Encrypter(enc.AES(key));
      final encrypted = encrypter.encrypt(plainText, iv: iv);
      return '$_newMarker${iv.base64}:${encrypted.base64}';
    } catch (e) {
      print("Encryption Error: $e");
      return "";
    }
  }

  static Future<String> decrypt(String combined) async {
    if (combined.isEmpty) return combined;

    if (combined.startsWith(_newMarker)) {
      if (_sessionKey == null) return "⚠️ Vault locked — unlock to read";
      return _decryptWith(combined.substring(_newMarker.length), _sessionKey!);
    }

    final legacy = await _getLegacyKey();
    if (legacy == null) {
      if (!combined.contains(':')) return combined;
      return "⚠️ Error decrypting data";
    }
    return _decryptWith(combined, legacy);
  }

  static String _decryptWith(String combined, enc.Key key) {
    if (!combined.contains(':')) return combined;
    try {
      final parts = combined.split(':');
      final iv = enc.IV.fromBase64(parts[0]);
      final encrypter = enc.Encrypter(enc.AES(key));
      return encrypter.decrypt64(parts[1], iv: iv);
    } catch (e) {
      print("Decryption Error: $e");
      return "⚠️ Error decrypting data";
    }
  }

  static Future<String?> migrateOne(String combined) async {
    if (combined.isEmpty) return null;
    if (combined.startsWith(_newMarker)) return null;

    final legacy = await _getLegacyKey();
    if (legacy == null) return null;

    if (!combined.contains(':')) return null;

    try {
      final decrypted = _decryptWith(combined, legacy);
      if (decrypted.startsWith("⚠️")) return combined;
      return await encrypt(decrypted);
    } catch (_) {
      return combined;
    }
  }

  static Uint8List _deriveKey(String password, Uint8List salt) {
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, _pbkdf2Iterations, _keyLen));
    return pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
  }

  static Uint8List _randomBytes(int length) {
    final rnd = Random.secure();
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = rnd.nextInt(256);
    }
    return bytes;
  }
}

// ============================================================================
// TOP-LEVEL FUNCTION FOR BACKGROUND ISOLATE
// ============================================================================
Uint8List deriveKeyInBackground(List<String> args) {
  final password = args[0];
  final saltBase64 = args[1];
  final salt = base64Decode(saltBase64);

  final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, 100000, 32));
  return pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
}