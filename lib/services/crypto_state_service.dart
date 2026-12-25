import 'dart:convert';
import 'dart:math' show Random;
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'package:pointycastle/asn1.dart';

/// Service facade — all methods delegate to top-level isolate-safe helpers.
/// Same public API as before; no ciphertext/key format changes.
class TextCryptoService {
  Future<String> encryptAes(String plainText, String password) async {
    return _encryptAesTopLevel(plainText, password);
  }

  Future<String> decryptAes(String base64Text, String password) async {
    return _decryptAesTopLevel(base64Text, password);
  }

  Future<String> encryptRsa(String plainText, String publicKeyPem) async {
    return _encryptRsaTopLevel(plainText, publicKeyPem);
  }

  Future<String> decryptRsa(String base64Text, String privateKeyPem) async {
    return _decryptRsaTopLevel(base64Text, privateKeyPem);
  }

  Future<String> encryptHybrid(String plainText, String publicKeyPem) async {
    return _encryptHybridTopLevel(plainText, publicKeyPem);
  }

  Future<String> decryptHybrid(String base64Text, String privateKeyPem) async {
    return _decryptHybridTopLevel(base64Text, privateKeyPem);
  }

  Future<Map<String, String>> generateRsaKeyPair() async {
    return _generateRsaKeyPairTopLevel();
  }
}

// ============================================================================
// TOP-LEVEL HELPERS — isolate-safe.
// All take primitives (String) or return primitives (String / Map<String,String>).
// No captured state → safe to pass to Isolate.run().
// ============================================================================

const int _pbkdf2Iterations = 100000;
const int _keyLen = 32;
const int _ivLen = 12;
const int _saltLen = 16;

// ---------- AES ----------
String _encryptAesTopLevel(String plainText, String password) {
  final salt = _randomBytes(_saltLen);
  final iv = _randomBytes(_ivLen);
  final key = _deriveKey(password, salt);

  final cipher = GCMBlockCipher(AESEngine())
    ..init(true, AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)));

  final cipherBytes =
  cipher.process(Uint8List.fromList(utf8.encode(plainText)));
  final combined = Uint8List.fromList([...salt, ...iv, ...cipherBytes]);
  return base64Encode(combined);
}

String _decryptAesTopLevel(String base64Text, String password) {
  final data = base64Decode(base64Text.trim());
  if (data.length < _saltLen + _ivLen + 16) {
    throw Exception("Invalid encrypted data.");
  }
  final salt = data.sublist(0, _saltLen);
  final iv = data.sublist(_saltLen, _saltLen + _ivLen);
  final cipherBytes = data.sublist(_saltLen + _ivLen);
  final key = _deriveKey(password, salt);

  final cipher = GCMBlockCipher(AESEngine())
    ..init(false, AEADParameters(KeyParameter(key), 128, iv, Uint8List(0)));

  try {
    return utf8.decode(cipher.process(cipherBytes));
  } catch (_) {
    throw Exception("Wrong password or corrupted data.");
  }
}

// ---------- RSA ----------
String _encryptRsaTopLevel(String plainText, String publicKeyPem) {
  final publicKey = _parsePublicKey(publicKeyPem);
  final encryptor = OAEPEncoding.withSHA256(RSAEngine())
    ..init(true, PublicKeyParameter<RSAPublicKey>(publicKey));

  final plainBytes = Uint8List.fromList(utf8.encode(plainText));
  final cipherBytes = encryptor.process(plainBytes);
  return base64Encode(cipherBytes);
}

String _decryptRsaTopLevel(String base64Text, String privateKeyPem) {
  final privateKey = _parsePrivateKey(privateKeyPem);
  final decryptor = OAEPEncoding.withSHA256(RSAEngine())
    ..init(false, PrivateKeyParameter<RSAPrivateKey>(privateKey));

  final cipherBytes = base64Decode(base64Text.trim());
  final plainBytes = decryptor.process(cipherBytes);
  return utf8.decode(plainBytes);
}

// ---------- Hybrid ----------
String _encryptHybridTopLevel(String plainText, String publicKeyPem) {
  final aesKeyBytes = _randomBytes(32);
  final salt = _randomBytes(_saltLen);
  final iv = _randomBytes(_ivLen);

  final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, _pbkdf2Iterations, _keyLen));
  final derivedKey = pbkdf2.process(aesKeyBytes);

  final aesCipher = GCMBlockCipher(AESEngine())
    ..init(
      true,
      AEADParameters(KeyParameter(derivedKey), 128, iv, Uint8List(0)),
    );
  final cipherText =
  aesCipher.process(Uint8List.fromList(utf8.encode(plainText)));

  final publicKey = _parsePublicKey(publicKeyPem);
  final rsaEncryptor = OAEPEncoding.withSHA256(RSAEngine())
    ..init(true, PublicKeyParameter<RSAPublicKey>(publicKey));
  final encryptedAesKey = rsaEncryptor.process(aesKeyBytes);

  final rsaLen = encryptedAesKey.length;
  final rsaLenBytes = Uint8List(4)
    ..buffer.asByteData().setUint32(0, rsaLen, Endian.big);
  final combined = Uint8List.fromList([
    ...rsaLenBytes,
    ...encryptedAesKey,
    ...salt,
    ...iv,
    ...cipherText,
  ]);
  return base64Encode(combined);
}

String _decryptHybridTopLevel(String base64Text, String privateKeyPem) {
  final data = base64Decode(base64Text.trim());
  if (data.length < 4) throw Exception("Invalid hybrid payload.");

  final rsaLen = data.buffer.asByteData(0, 4).getUint32(0, Endian.big);
  if (data.length < 4 + rsaLen + _saltLen + _ivLen + 16) {
    throw Exception("Invalid hybrid payload.");
  }

  final encryptedAesKey = data.sublist(4, 4 + rsaLen);
  final salt = data.sublist(4 + rsaLen, 4 + rsaLen + _saltLen);
  final iv =
  data.sublist(4 + rsaLen + _saltLen, 4 + rsaLen + _saltLen + _ivLen);
  final cipherText = data.sublist(4 + rsaLen + _saltLen + _ivLen);

  final privateKey = _parsePrivateKey(privateKeyPem);
  final rsaDecryptor = OAEPEncoding.withSHA256(RSAEngine())
    ..init(false, PrivateKeyParameter<RSAPrivateKey>(privateKey));
  final aesKeyBytes = rsaDecryptor.process(encryptedAesKey);

  final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, _pbkdf2Iterations, _keyLen));
  final derivedKey = pbkdf2.process(aesKeyBytes);

  final aesCipher = GCMBlockCipher(AESEngine())
    ..init(
      false,
      AEADParameters(KeyParameter(derivedKey), 128, iv, Uint8List(0)),
    );
  final plainBytes = aesCipher.process(cipherText);
  return utf8.decode(plainBytes);
}

// ---------- Key generation ----------
Map<String, String> _generateRsaKeyPairTopLevel() {
  final secureRandom = FortunaRandom();
  final seed = Uint8List.fromList(
    List<int>.generate(32, (_) => Random.secure().nextInt(256)),
  );
  secureRandom.seed(KeyParameter(seed));

  final params = RSAKeyGeneratorParameters(BigInt.parse('65537'), 2048, 64);
  final generator = RSAKeyGenerator()
    ..init(ParametersWithRandom(params, secureRandom));

  final pair = generator.generateKeyPair();
  final publicKey = pair.publicKey as RSAPublicKey;
  final privateKey = pair.privateKey as RSAPrivateKey;

  return {
    'public': _encodePublicKeyPem(publicKey),
    'private': _encodePrivateKeyPem(privateKey),
  };
}

// ---------- Shared helpers ----------
Uint8List _randomBytes(int length) {
  final rnd = Random.secure();
  final bytes = Uint8List(length);
  for (var i = 0; i < length; i++) {
    bytes[i] = rnd.nextInt(256);
  }
  return bytes;
}

Uint8List _deriveKey(String password, Uint8List salt) {
  final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, _pbkdf2Iterations, _keyLen));
  return pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
}

RSAPublicKey _parsePublicKey(String pem) {
  final cleaned = pem
      .replaceAll('-----BEGIN PUBLIC KEY-----', '')
      .replaceAll('-----END PUBLIC KEY-----', '')
      .replaceAll(RegExp(r'\s'), '');
  final der = base64Decode(cleaned);
  final asn1 = ASN1Parser(der);
  final seq = asn1.nextObject() as ASN1Sequence;

  final elements = seq.elements!;
  final modulus = (elements[0] as ASN1Integer).integer!;
  final exponent = (elements[1] as ASN1Integer).integer!;
  return RSAPublicKey(modulus, exponent);
}

RSAPrivateKey _parsePrivateKey(String pem) {
  try {
    final cleaned = pem
        .replaceAll('-----BEGIN RSA PRIVATE KEY-----', '')
        .replaceAll('-----END RSA PRIVATE KEY-----', '')
        .replaceAll(RegExp(r'\s'), '');
    final der = base64Decode(cleaned);
    final asn1 = ASN1Parser(der);
    final seq = asn1.nextObject() as ASN1Sequence;

    final elements = seq.elements!;
    final n = (elements[1] as ASN1Integer).integer!;
    final d = (elements[3] as ASN1Integer).integer!;
    final p = (elements[4] as ASN1Integer).integer!;
    final q = (elements[5] as ASN1Integer).integer!;
    return RSAPrivateKey(n, d, p, q);
  } catch (e) {
    throw Exception("Invalid private key format. Please check the key.");
  }
}

String _encodePublicKeyPem(RSAPublicKey key) {
  final seq = ASN1Sequence()
    ..add(ASN1Integer(key.modulus!))
    ..add(ASN1Integer(key.exponent!));
  final der = seq.encode();
  return '-----BEGIN PUBLIC KEY-----\n${base64Encode(der)}\n-----END PUBLIC KEY-----';
}

String _encodePrivateKeyPem(RSAPrivateKey key) {
  final seq = ASN1Sequence()
    ..add(ASN1Integer(BigInt.zero))
    ..add(ASN1Integer(key.modulus!))
    ..add(ASN1Integer(key.publicExponent!))
    ..add(ASN1Integer(key.privateExponent!))
    ..add(ASN1Integer(key.p!))
    ..add(ASN1Integer(key.q!));
  final der = seq.encode();
  return '-----BEGIN RSA PRIVATE KEY-----\n${base64Encode(der)}\n-----END RSA PRIVATE KEY-----';
}

// ============================================================================
// PUBLIC ISOLATE-SAFE WRAPPERS
// IMPORTANT: these are SYNCHRONOUS (no async) so Isolate.run() returns the
// actual String/Map instead of an unresolved Future.
// ============================================================================

String encryptAesIsolate(String plainText, String password) =>
    _encryptAesTopLevel(plainText, password);

String decryptAesIsolate(String base64Text, String password) =>
    _decryptAesTopLevel(base64Text, password);

String encryptRsaIsolate(String plainText, String publicKeyPem) =>
    _encryptRsaTopLevel(plainText, publicKeyPem);

String decryptRsaIsolate(String base64Text, String privateKeyPem) =>
    _decryptRsaTopLevel(base64Text, privateKeyPem);

String encryptHybridIsolate(String plainText, String publicKeyPem) =>
    _encryptHybridTopLevel(plainText, publicKeyPem);

String decryptHybridIsolate(String base64Text, String privateKeyPem) =>
    _decryptHybridTopLevel(base64Text, privateKeyPem);

Map<String, String> generateRsaKeyPairIsolate() =>
    _generateRsaKeyPairTopLevel();