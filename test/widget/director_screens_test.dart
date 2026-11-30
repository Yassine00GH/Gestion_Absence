import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';
import 'package:projet_absence/domain/repositories/director_repository.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:projet_absence/presentation/screens/director/director_home_screen.dart';
import 'package:provider/provider.dart';

class MockDirectorRepository extends Mock implements DirectorRepository {}
class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockDirectorRepository mockDirectorRepo;
  late MockAuthRepository mockAuthRepo;
  late DirectorProvider directorProvider;
  late AuthProvider authProvider;

  const directorProfile = Profile(
    id: 'd1',
    email: 'dir@test.tn',
    fullName: 'M. Le Directeur',
    role: UserRole.director,
    isActive: true,
  );

  setUp(() {
    mockDirectorRepo = MockDirectorRepository();
    mockAuthRepo = MockAuthRepository();

    when(() => mockDirectorRepo.getClasses()).thenAnswer(
      (_) async => [const ClassEntity(id: 'c1', name: 'DSI3-A')],
    );
    when(() => mockDirectorRepo.getSubjects()).thenAnswer(
      (_) async => [const SubjectEntity(id: 's1', name: 'Flutter', code: 'DEV-FLUT')],
    );
    when(() => mockDirectorRepo.getTeachingAssignments()).thenAnswer(
      (_) async => [
        const TeachingAssignmentEntity(
          id: 'a1',
          teacherId: 't1',
          teacherName: 'Prof Karim',
          subjectId: 's1',
          subjectName: 'Flutter',
          classId: 'c1',
          className: 'DSI3-A',
        ),
      ],
    );
    when(() => mockDirectorRepo.getAllProfiles()).thenAnswer(
      (_) async => [
        directorProfile,
        const Profile(
          id: 't1',
          email: 'prof@test.tn',
          fullName: 'Prof Karim',
          role: UserRole.teacher,
          isActive: true,
        ),
        const Profile(
          id: 's1',
          email: 'etudiant@test.tn',
          fullName: 'Aziz Etudiant',
          role: UserRole.student,
          isActive: true,
          classId: 'c1',
        ),
      ],
    );
    when(() => mockDirectorRepo.getAbsenceThreshold()).thenAnswer((_) async => 3);
    when(() => mockDirectorRepo.getStudentsAboveThreshold()).thenAnswer(
      (_) async => [
        const ThresholdAlertEntity(
          studentId: 's1',
          studentName: 'Aziz Etudiant',
          studentEmail: 'etudiant@test.tn',
          className: 'DSI3-A',
          unjustifiedAbsences: 4,
          configuredThreshold: 3,
        ),
      ],
    );
    when(() => mockDirectorRepo.getGlobalAbsenceStats()).thenAnswer(
      (_) async => [
        {
          'subject_name': 'Flutter',
          'class_name': 'DSI3-A',
          'absence_rate_percent': 25.0,
          'absent_count': 1,
          'total_sessions': 4,
        },
      ],
    );

    directorProvider = DirectorProvider(directorRepository: mockDirectorRepo);
    authProvider = AuthProvider(authRepository: mockAuthRepo);
    when(() => mockAuthRepo.signIn(email: any(named: 'email'), password: any(named: 'password')))
        .thenAnswer((_) async => directorProfile);
  });

  testWidgets('DirectorHomeScreen displays navigation tabs and loads data',
      (WidgetTester tester) async {
    await authProvider.signIn(email: 'dir@test.tn', password: '123');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<DirectorProvider>.value(value: directorProvider),
        ],
        child: const MaterialApp(
          home: DirectorHomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Espace Directeur'), findsOneWidget);
    expect(find.text('Classes'), findsOneWidget);
    expect(find.text('Affectations'), findsOneWidget);
    expect(find.text('Comptes'), findsOneWidget);

    // Initial tab shows Classes & Subjects
    expect(find.text('DSI3-A'), findsOneWidget);
    expect(find.text('Flutter'), findsOneWidget);

    // Switch to Affectations tab
    await tester.tap(find.text('Affectations'));
    await tester.pumpAndSettle();
    expect(find.text('Prof Karim'), findsOneWidget);

    // Switch to Comptes tab
    await tester.tap(find.text('Comptes'));
    await tester.pumpAndSettle();
    expect(find.text('Aziz Etudiant'), findsOneWidget);

    // Switch to Stats tab
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Seuil d\'alerte d\'absences'), findsOneWidget);
    expect(find.text('4 abs.'), findsOneWidget);
  });
}

