import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';

/// Abstract contract for authentication operations.
abstract class AuthRepository {
  /// Returns the currently authenticated user's [Profile], or `null` if signed out.
  Future<Profile?> getCurrentProfile();

  /// Authenticates a user with [email] and [password] and returns their [Profile].
  Future<Profile> signIn({
    required String email,
    required String password,
  });

  /// Registers a new user (student or teacher only) and returns their [Profile].
  Future<Profile> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
  });

  /// Signs out the current user.
  Future<void> signOut();
}

