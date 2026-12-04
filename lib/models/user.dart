class UserModel {
  final int? id;
  final String firstName;
  final String username;
  final String email;
  final String passwordHash;
  final String? lastLoggedIn;
  final String createdAt;
  final bool isVerified;
  final String? profilePic;
  final bool biometricEnabled; // 👈 ADD THIS

  UserModel({
    this.id,
    required this.firstName,
    required this.username,
    required this.email,
    required this.passwordHash,
    this.lastLoggedIn,
    required this.createdAt,
    required this.isVerified,
    this.profilePic,
    this.biometricEnabled = false, // 👈 ADD THIS
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'firstName': firstName,
      'username': username,
      'email': email,
      'passwordHash': passwordHash,
      'lastLoggedIn': lastLoggedIn,
      'createdAt': createdAt,
      'isVerified': isVerified ? 1 : 0,
      'profilePic': profilePic,
      'biometricEnabled': biometricEnabled ? 1 : 0, // 👈 ADD THIS
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'],
      firstName: map['firstName'],
      username: map['username'],
      email: map['email'],
      passwordHash: map['passwordHash'],
      lastLoggedIn: map['lastLoggedIn'],
      createdAt: map['createdAt'],
      isVerified: map['isVerified'] == 1,
      profilePic: map['profilePic'],
      biometricEnabled: map['biometricEnabled'] == 1, // 👈 ADD THIS
    );
  }
}