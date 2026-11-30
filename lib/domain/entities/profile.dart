import 'package:projet_absence/domain/entities/user_role.dart';

/// Domain entity representing an authenticated user's profile.
class Profile {
  final String id;
  final String email;
  final String fullName;
  final UserRole role;
  final bool isActive;
  final String? classId;

  const Profile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
    this.classId,
  });

  Profile copyWith({
    String? id,
    String? email,
    String? fullName,
    UserRole? role,
    bool? isActive,
    String? classId,
  }) {
    return Profile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      classId: classId ?? this.classId,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Profile &&
        other.id == id &&
        other.email == email &&
        other.fullName == fullName &&
        other.role == role &&
        other.isActive == isActive &&
        other.classId == classId;
  }

  @override
  int get hashCode => Object.hash(
        id,
        email,
        fullName,
        role,
        isActive,
        classId,
      );
}

