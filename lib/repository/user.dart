import 'package:bcrypt/bcrypt.dart';
import '../database/database_helper.dart';
import '../models/user.dart';

class UserRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  // ==========================================
  // AUTH & USER MANAGEMENT
  // ==========================================

  // 1. Check if a user exists
  Future<bool> checkIfUserExists() async {
    final db = await _dbHelper.database;
    final result = await db.query('users', limit: 1);
    return result.isNotEmpty;
  }

  // 2. Get the user
  Future<UserModel?> getUser() async {
    final db = await _dbHelper.database;
    final result = await db.query('users', limit: 1);
    if (result.isNotEmpty) {
      return UserModel.fromMap(result.first);
    }
    return null;
  }

  // 3. Create Account
  Future<void> createUser({
    required String firstName,
    required String username,
    required String email,
    required String password,
  }) async {
    final db = await _dbHelper.database;

    // Hash the password with Bcrypt
    final passwordHash = BCrypt.hashpw(password, BCrypt.gensalt());

    final newUser = UserModel(
      firstName: firstName,
      username: username,
      email: email,
      passwordHash: passwordHash,
      createdAt: DateTime.now().toIso8601String(),
      isVerified: false,
      profilePic: null,
      biometricEnabled: false,
    );

    await db.insert('users', newUser.toMap());
  }

  // 4. Verify User
  Future<void> verifyUser() async {
    final db = await _dbHelper.database;
    await db.update('users', {'isVerified': 1});
  }

  // 5. Login
  Future<UserModel?> login(String username, String password) async {
    final db = await _dbHelper.database;

    final result = await db.query(
      'users',
      where: 'username = ? AND isVerified = 1',
      whereArgs: [username],
    );

    if (result.isEmpty) return null;

    final savedUser = UserModel.fromMap(result.first);

    // 🔥 FIX: Use BCrypt.checkpw to compare hashed passwords
    final bool isPasswordCorrect = BCrypt.checkpw(password, savedUser.passwordHash);

    if (!isPasswordCorrect) return null;

    final now = DateTime.now().toIso8601String();
    await db.update(
      'users',
      {'lastLoggedIn': now},
      where: 'id = ?',
      whereArgs: [savedUser.id],
    );

    return savedUser;
  }

  // 6. Delete Unverified User
  Future<void> deleteUnverifiedUser() async {
    final db = await _dbHelper.database;
    await db.delete('users', where: 'isVerified = ?', whereArgs: [0]);
  }

  // ==========================================
  // PROFILE MANAGEMENT
  // ==========================================

  // 7. Verify Password (FIXED with BCrypt.checkpw)
  Future<bool> verifyPassword(String password) async {
    final user = await getUser();
    if (user == null || user.passwordHash.isEmpty) return false;

    try {
      return BCrypt.checkpw(password, user.passwordHash);
    } catch (e) {
      return false;
    }
  }

  // 8. Update User Profile (Name, Username, Email, Picture)
  Future<void> updateUserProfile({
    required int id,
    required String firstName,
    required String username,
    required String email,
    required String profilePic,
  }) async {
    final db = await _dbHelper.database;
    await db.update(
      'users',
      {
        'firstName': firstName,
        'username': username,
        'email': email,
        'profilePic': profilePic,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // 9. Update Profile Picture Only
  Future<void> updateProfilePic(String picPath) async {
    final db = await _dbHelper.database;
    await db.update('users', {'profilePic': picPath});
  }

  // 10. Check if Email is Taken
  Future<bool> isEmailTaken(String email, int currentUserId) async {
    final db = await _dbHelper.database;
    final result = await db.query(
      'users',
      where: 'email = ? AND id != ?',
      whereArgs: [email, currentUserId],
    );
    return result.isNotEmpty;
  }

  // ==========================================
  // SECURITY & PREFERENCES
  // ==========================================

  // 11. Check Biometric Status
  Future<bool> isBiometricEnabled() async {
    final db = await _dbHelper.database;
    final result = await db.query('users', limit: 1);
    if (result.isNotEmpty) {
      final user = UserModel.fromMap(result.first);
      return user.biometricEnabled;
    }
    return false;
  }

  // 12. Toggle Biometric
  Future<void> toggleBiometric(bool isEnabled) async {
    final db = await _dbHelper.database;
    await db.update(
      'users',
      {'biometricEnabled': isEnabled ? 1 : 0},
    );
  }

  // 13. Update Password
  Future<void> updatePassword(String newPassword) async {
    final db = await _dbHelper.database;
    final passwordHash = BCrypt.hashpw(newPassword, BCrypt.gensalt());
    await db.update('users', {'passwordHash': passwordHash});
  }
}