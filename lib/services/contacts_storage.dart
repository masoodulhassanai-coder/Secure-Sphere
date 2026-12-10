import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Contact {
  final String id;
  final String name;
  final String key;
  final String keyType; // 'public' or 'private'
  final DateTime createdAt;

  Contact({
    required this.id,
    required this.name,
    required this.key,
    required this.keyType,
    required this.createdAt,
  });

  bool get isPublic => keyType == 'public';
  bool get isPrivate => keyType == 'private';

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'key': key,
    'keyType': keyType,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Contact.fromJson(Map<String, dynamic> json) => Contact(
    id: json['id'] as String,
    name: json['name'] as String,
    key: json['key'] as String,
    keyType: (json['keyType'] as String?) ?? 'public',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}

class ContactsStorage {
  static const String _storageKey = 'contact_keys';
  static const _storage = FlutterSecureStorage();

  Future<void> wipeAllContacts() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (e) {
      print("Failed to wipe contacts: $e");
    }
  }

  Future<List<Contact>> getAll() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return [];
      final List decoded = jsonDecode(raw) as List;
      return decoded
          .map((e) => Contact.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      print("Failed to load contacts: $e");
      return [];
    }
  }

  Future<List<Contact>> getPublicKeys() async {
    final all = await getAll();
    return all.where((c) => c.isPublic).toList();
  }

  Future<List<Contact>> getPrivateKeys() async {
    final all = await getAll();
    return all.where((c) => c.isPrivate).toList();
  }

  Future<void> saveAll(List<Contact> contacts) async {
    final raw = jsonEncode(contacts.map((e) => e.toJson()).toList());
    await _storage.write(key: _storageKey, value: raw);
  }

  Future<bool> addContact({
    required String name,
    required String key,
    required String keyType,
  }) async {
    try {
      final all = await getAll();

      if (all.length >= 50) {
        return false; // Limit reached
      }

      final contact = Contact(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        key: key,
        keyType: keyType,
        createdAt: DateTime.now(),
      );

      all.add(contact);
      await saveAll(all);
      return true; // Success
    } catch (e) {
      return false; // Safe failure
    }
  }

  Future<void> deleteContact(String id) async {
    final all = await getAll();
    all.removeWhere((c) => c.id == id);
    await saveAll(all);
  }

  Future<void> migrateOldContacts() async {
    final all = await getAll();
    bool changed = false;
    for (int i = 0; i < all.length; i++) {
      if (all[i].keyType.isEmpty) {
        all[i] = Contact(
          id: all[i].id,
          name: all[i].name,
          key: all[i].key,
          keyType: 'public',
          createdAt: all[i].createdAt,
        );
        changed = true;
      }
    }
    if (changed) await saveAll(all);
  }
}