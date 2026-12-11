import 'dart:convert';
import 'dart:isolate';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'crypto_state_service.dart';

class RsaKeyPair {
  final String id;
  final String name;
  final String publicKey;
  final String privateKey;
  final DateTime createdAt;

  RsaKeyPair({
    required this.id,
    required this.name,
    required this.publicKey,
    required this.privateKey,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'publicKey': publicKey,
    'privateKey': privateKey,
    'createdAt': createdAt.toIso8601String(),
  };

  factory RsaKeyPair.fromJson(Map<String, dynamic> json) => RsaKeyPair(
    id: json['id'] as String,
    name: json['name'] as String,
    publicKey: json['publicKey'] as String,
    privateKey: json['privateKey'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}

class RsaKeyStorage {
  static const String _storageKey = 'rsa_key_pairs';
  static const _storage = FlutterSecureStorage();

  Future<List<RsaKeyPair>> getAll() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return [];
      final List decoded = jsonDecode(raw) as List;
      return decoded
          .map((e) => RsaKeyPair.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      print("Failed to load RSA keys: $e");
      return [];
    }
  }

  Future<void> saveAll(List<RsaKeyPair> pairs) async {
    final raw = jsonEncode(pairs.map((e) => e.toJson()).toList());
    await _storage.write(key: _storageKey, value: raw);
  }

  /// Generates a new RSA keypair on a background isolate and saves it.
  /// Returns the created pair.
  Future<RsaKeyPair> addPair(String name) async {
    final all = await getAll();

    // Cap at 50 keys — prevents storage overflow.
    if (all.length >= 50) {
      throw Exception(
          "Key limit reached (50 max). Delete some to generate new ones.");
    }

    // RSA-2048 keygen takes 1-3s — run on worker isolate to avoid UI freeze.
    // generateRsaKeyPairIsolate is a public top-level function in
    // text_crypto_service.dart, so it's reachable here and sendable.
    final generated = await Isolate.run(generateRsaKeyPairIsolate);

    final pair = RsaKeyPair(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      publicKey: generated['public']!,
      privateKey: generated['private']!,
      createdAt: DateTime.now(),
    );
    all.add(pair);
    await saveAll(all);
    return pair;
  }

  Future<void> deletePair(String id) async {
    final all = await getAll();
    all.removeWhere((p) => p.id == id);
    await saveAll(all);
  }

  Future<void> renamePair(String id, String newName) async {
    final all = await getAll();
    final idx = all.indexWhere((p) => p.id == id);
    if (idx >= 0) {
      all[idx] = RsaKeyPair(
        id: all[idx].id,
        name: newName,
        publicKey: all[idx].publicKey,
        privateKey: all[idx].privateKey,
        createdAt: all[idx].createdAt,
      );
      await saveAll(all);
    }
  }

  Future<void> clearAll() async {
    await _storage.delete(key: _storageKey);
  }
}