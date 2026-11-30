import 'package:projet_absence/data/datasources/remote/auth_remote_datasource.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';

/// Concrete implementation of [AuthRepository].
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource remoteDataSource;

  const AuthRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Profile?> getCurrentProfile() {
    return remoteDataSource.getCurrentProfile();
  }

  @override
  Future<Profile> signIn({
    required String email,
    required String password,
  }) {
    return remoteDataSource.signIn(email: email, password: password);
  }

  @override
  Future<Profile> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
  }) {
    return remoteDataSource.signUp(
      email: email,
      password: password,
      fullName: fullName,
      role: role,
    );
  }

  @override
  Future<void> signOut() {
    return remoteDataSource.signOut();
  }
}

