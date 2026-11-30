import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/profile_model.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late AuthProvider authProvider;

  const testStudentProfile = Profile(
    id: 'user-123',
    email: 'etudiant@iset.tn',
    fullName: 'Mohamed Aziz',
    role: UserRole.student,
    isActive: true,
    classId: 'class-dsi3a',
  );

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    authProvider = AuthProvider(authRepository: mockAuthRepository);
  });

  group('ProfileModel', () {
    test('fromJson and toJson serialize and deserialize properly', () {
      final json = {
        'id': 'user-123',
        'email': 'etudiant@iset.tn',
        'full_name': 'Mohamed Aziz',
        'role': 'student',
        'is_active': true,
        'class_id': 'class-dsi3a',
      };

      final model = ProfileModel.fromJson(json);

      expect(model.id, 'user-123');
      expect(model.email, 'etudiant@iset.tn');
      expect(model.fullName, 'Mohamed Aziz');
      expect(model.role, UserRole.student);
      expect(model.isActive, isTrue);
      expect(model.classId, 'class-dsi3a');
      expect(model.toJson()['role'], 'student');
    });
  });

  group('AuthProvider', () {
    test('initial state has null profile, isLoading false, no error', () {
      expect(authProvider.currentProfile, isNull);
      expect(authProvider.isLoading, isFalse);
      expect(authProvider.errorMessage, isNull);
      expect(authProvider.isAuthenticated, isFalse);
    });

    test('signIn success sets currentProfile and clears errorMessage', () async {
      when(
        () => mockAuthRepository.signIn(
          email: 'etudiant@iset.tn',
          password: 'password123',
        ),
      ).thenAnswer((_) async => testStudentProfile);

      final result = await authProvider.signIn(
        email: 'etudiant@iset.tn',
        password: 'password123',
      );

      expect(result, isTrue);
      expect(authProvider.currentProfile, testStudentProfile);
      expect(authProvider.isAuthenticated, isTrue);
      expect(authProvider.isLoading, isFalse);
      expect(authProvider.errorMessage, isNull);
    });

    test('signIn failure sets readable errorMessage and returns false', () async {
      when(
        () => mockAuthRepository.signIn(
          email: 'etudiant@iset.tn',
          password: 'wrong',
        ),
      ).thenThrow(const AuthFailure('Email ou mot de passe incorrect.'));

      final result = await authProvider.signIn(
        email: 'etudiant@iset.tn',
        password: 'wrong',
      );

      expect(result, isFalse);
      expect(authProvider.currentProfile, isNull);
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.errorMessage, 'Email ou mot de passe incorrect.');
    });

    test('signUp success sets currentProfile for chosen role', () async {
      when(
        () => mockAuthRepository.signUp(
          email: 'etudiant@iset.tn',
          password: 'password123',
          fullName: 'Mohamed Aziz',
          role: UserRole.student,
        ),
      ).thenAnswer((_) async => testStudentProfile);

      final result = await authProvider.signUp(
        email: 'etudiant@iset.tn',
        password: 'password123',
        fullName: 'Mohamed Aziz',
        role: UserRole.student,
      );

      expect(result, isTrue);
      expect(authProvider.currentProfile?.role, UserRole.student);
      expect(authProvider.errorMessage, isNull);
    });

    test('signUp with inactive account keeps user unauthenticated until director activation', () async {
      const inactiveStudent = Profile(
        id: 'user-inactive',
        email: 'nouveau@iset.tn',
        fullName: 'Nouveau Compte',
        role: UserRole.student,
        isActive: false,
      );
      when(
        () => mockAuthRepository.signUp(
          email: 'nouveau@iset.tn',
          password: 'password123',
          fullName: 'Nouveau Compte',
          role: UserRole.student,
        ),
      ).thenAnswer((_) async => inactiveStudent);

      final result = await authProvider.signUp(
        email: 'nouveau@iset.tn',
        password: 'password123',
        fullName: 'Nouveau Compte',
        role: UserRole.student,
      );

      expect(result, isTrue);
      expect(authProvider.currentProfile, isNull);
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.pendingActivationMessage, isNotNull);
    });

    test('signOut clears currentProfile', () async {
      when(
        () => mockAuthRepository.signIn(
          email: 'etudiant@iset.tn',
          password: 'password123',
        ),
      ).thenAnswer((_) async => testStudentProfile);
      when(() => mockAuthRepository.signOut()).thenAnswer((_) async {});

      await authProvider.signIn(
        email: 'etudiant@iset.tn',
        password: 'password123',
      );
      expect(authProvider.isAuthenticated, isTrue);

      await authProvider.signOut();

      expect(authProvider.currentProfile, isNull);
      expect(authProvider.isAuthenticated, isFalse);
    });
  });
}

