import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/screens/auth/auth_gate.dart';
import 'package:projet_absence/presentation/screens/auth/register_screen.dart';
import 'package:provider/provider.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late AuthProvider authProvider;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    authProvider = AuthProvider(authRepository: mockAuthRepository);
  });

  Widget buildTestableWidget(Widget child) {
    return ChangeNotifierProvider<AuthProvider>.value(
      value: authProvider,
      child: MaterialApp(home: child),
    );
  }

  testWidgets('LoginScreen validates empty fields and calls signIn when valid',
      (WidgetTester tester) async {
    when(() => mockAuthRepository.getCurrentProfile())
        .thenAnswer((_) async => null);
    when(
      () => mockAuthRepository.signIn(
        email: 'enseignant@iset.tn',
        password: 'password123',
      ),
    ).thenAnswer(
      (_) async => const Profile(
        id: 'teacher-1',
        email: 'enseignant@iset.tn',
        fullName: 'Prof. Karim',
        role: UserRole.teacher,
        isActive: true,
      ),
    );

    await tester.pumpWidget(buildTestableWidget(const AuthGate()));
    await tester.pumpAndSettle();

    expect(find.text('Connexion'), findsWidgets);

    // Tap login button with empty fields -> validation errors in French
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pump();

    expect(find.text('Veuillez saisir votre adresse email.'), findsOneWidget);
    expect(find.text('Veuillez saisir votre mot de passe.'), findsOneWidget);

    // Fill email & password and submit
    await tester.enterText(
      find.byKey(const Key('login_email_field')),
      'enseignant@iset.tn',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'password123',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    // Redirected to TeacherHomeScreen
    expect(find.text('Espace Enseignant'), findsOneWidget);
    expect(find.textContaining('Prof. Karim'), findsOneWidget);
  });

  testWidgets(
      'RegisterScreen allows choosing Étudiant or Enseignant (never Directeur)',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildTestableWidget(const RegisterScreen()));

    expect(find.text('Étudiant'), findsOneWidget);
    expect(find.text('Enseignant'), findsOneWidget);
    expect(find.text('Directeur'), findsNothing);
  });

  testWidgets(
      'AuthGate redirects director to DirectorHomeScreen and allows signOut',
      (WidgetTester tester) async {
    when(
      () => mockAuthRepository.signIn(
        email: 'directeur@iset.tn',
        password: 'password123',
      ),
    ).thenAnswer(
      (_) async => const Profile(
        id: 'dir-1',
        email: 'directeur@iset.tn',
        fullName: 'Mme. La Directrice',
        role: UserRole.director,
        isActive: true,
      ),
    );
    when(() => mockAuthRepository.signOut()).thenAnswer((_) async {});

    await authProvider.signIn(
      email: 'directeur@iset.tn',
      password: 'password123',
    );

    await tester.pumpWidget(buildTestableWidget(const AuthGate()));
    await tester.pumpAndSettle();

    expect(find.text('Espace Directeur'), findsOneWidget);
    expect(find.textContaining('Mme. La Directrice'), findsOneWidget);

    // Tap logout icon button
    await tester.tap(find.byKey(const Key('logout_button')));
    await tester.pumpAndSettle();

    expect(find.text('Connexion'), findsWidgets);
  });
}

