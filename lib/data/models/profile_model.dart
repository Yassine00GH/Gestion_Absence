import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';

/// Data model for [Profile] serializing to/from Supabase `profiles` table rows.
class ProfileModel extends Profile {
  const ProfileModel({
    required super.id,
    required super.email,
    required super.fullName,
    required super.role,
    required super.isActive,
    super.classId,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      email: (json['email'] as String?) ?? '',
      fullName: (json['full_name'] as String?) ?? '',
      role: UserRole.fromString(json['role'] as String?),
      isActive: (json['is_active'] as bool?) ?? true,
      classId: json['class_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'role': role.value,
      'is_active': isActive,
      'class_id': classId,
    };
  }
}

