import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('secure_sphere.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 6,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        firstName TEXT NOT NULL,
        username TEXT NOT NULL UNIQUE,
        email TEXT NOT NULL UNIQUE,
        passwordHash TEXT NOT NULL,
        lastLoggedIn TEXT,
        createdAt TEXT NOT NULL,
        isVerified INTEGER NOT NULL DEFAULT 0,
        profilePic TEXT,
        biometricEnabled INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE master_auth (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        masterHash TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE vault (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        appName TEXT NOT NULL,
        username TEXT NOT NULL,
        encryptedPassword TEXT NOT NULL,
        notes TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE secure_notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        encryptedContent TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE _vaultMeta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 4) {
      await db.execute('DROP TABLE IF EXISTS guard_logs');
      await db.execute('''
        CREATE TABLE master_auth (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          masterHash TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE vault (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          appName TEXT NOT NULL,
          username TEXT NOT NULL,
          encryptedPassword TEXT NOT NULL,
          notes TEXT,
          createdAt TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 5) {
      await db.execute('''
        CREATE TABLE secure_notes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          encryptedContent TEXT NOT NULL,
          createdAt TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE _vaultMeta (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');
    }
  }

  // ✅ FIX: Close database safely to prevent memory leaks
  Future close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  // ===================== MASTER AUTH =====================

  Future<void> setMasterPassword(String hash) async {
    final db = await instance.database;
    await db.delete('master_auth');
    await db.insert('master_auth', {'masterHash': hash});
  }

  Future<String?> getMasterPasswordHash() async {
    final db = await instance.database;
    final result = await db.query('master_auth', limit: 1);
    if (result.isNotEmpty) return result.first['masterHash'] as String;
    return null;
  }

  // ===================== VAULT =====================

  Future<int> insertVaultItem(Map<String, dynamic> item) async {
    final db = await instance.database;
    return await db.insert('vault', item);
  }

  Future<List<Map<String, dynamic>>> getVaultItems() async {
    final db = await instance.database;
    return await db.query('vault', orderBy: 'createdAt DESC');
  }

  Future<void> deleteVaultItem(int id) async {
    final db = await instance.database;
    await db.delete('vault', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateVaultEncryptedFields(
      int id, {
        required String appName,
        required String username,
        required String encryptedPassword,
        required String notes,
      }) async {
    final db = await instance.database;
    await db.update(
      'vault',
      {
        'appName': appName,
        'username': username,
        'encryptedPassword': encryptedPassword,
        'notes': notes,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ===================== NOTES =====================

  Future<int> insertNote(Map<String, dynamic> note) async {
    final db = await instance.database;
    return await db.insert('secure_notes', note);
  }

  Future<List<Map<String, dynamic>>> getNotes() async {
    final db = await instance.database;
    return await db.query('secure_notes', orderBy: 'createdAt DESC');
  }

  Future<void> deleteNote(int id) async {
    final db = await instance.database;
    await db.delete('secure_notes', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateNoteEncryptedFields(
      int id, {
        required String title,
        required String encryptedContent,
      }) async {
    final db = await instance.database;
    await db.update(
      'secure_notes',
      {'title': title, 'encryptedContent': encryptedContent},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ===================== META (key/value) =====================

  Future<String?> getMeta(String key) async {
    final db = await instance.database;
    final rows = await db.query(
      '_vaultMeta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setMeta(String key, String value) async {
    final db = await instance.database;
    await db.insert(
      '_vaultMeta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteMeta(String key) async {
    final db = await instance.database;
    await db.delete('_vaultMeta', where: 'key = ?', whereArgs: [key]);
  }
}