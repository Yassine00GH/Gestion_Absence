import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';

/// Simple use cases for authentication operations.
class SignInUseCase {
  final AuthRepository repository;

  const SignInUseCase(this.repository);

  Future<Profile> call({required String email, required String password}) {
    return repository.signIn(email: email, password: password);
  }
}

class SignUpUseCase {
  final AuthRepository repository;

  const SignUpUseCase(this.repository);

  Future<Profile> call({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
  }) {
    return repository.signUp(
      email: email,
      password: password,
      fullName: fullName,
      role: role,
    );
  }
}

class SignOutUseCase {
  final AuthRepository repository;

  const SignOutUseCase(this.repository);

  Future<void> call() => repository.signOut();
}

