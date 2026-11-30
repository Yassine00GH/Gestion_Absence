import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';
import 'package:projet_absence/domain/repositories/teacher_repository.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_provider.dart';
import 'package:projet_absence/presentation/screens/teacher/roll_call_screen.dart';
import 'package:projet_absence/presentation/screens/teacher/teacher_home_screen.dart';
import 'package:provider/provider.dart';

class MockTeacherRepository extends Mock implements TeacherRepository {}
class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockTeacherRepository mockTeacherRepo;
  late MockAuthRepository mockAuthRepo;
  late TeacherProvider teacherProvider;
  late AuthProvider authProvider;

  final today = DateTime.now();
  final now = DateTime(today.year, today.month, today.day, 8, 30);
  final testSession = SessionEntity(
    id: 'sess-1',
    classId: 'c1',
    className: 'DSI3-A',
    subjectId: 's1',
    subjectName: 'Développement Flutter',
    teacherId: 't1',
    startsAt: now,
    endsAt: now.add(const Duration(hours: 2)),
    status: 'planned',
  );

  const testAssignment = TeachingAssignmentEntity(
    id: 'a1',
    teacherId: 't1',
    teacherName: 'Prof. Karim',
    subjectId: 's1',
    subjectName: 'Développement Flutter',
    classId: 'c1',
    className: 'DSI3-A',
  );

  const testStudent = Profile(
    id: 'st1',
    email: 'etudiant@test.tn',
    fullName: 'Aziz Etudiant',
    role: UserRole.student,
    isActive: true,
    classId: 'c1',
  );

  const teacherProfile = Profile(
    id: 't1',
    email: 'prof@test.tn',
    fullName: 'Prof. Karim',
    role: UserRole.teacher,
    isActive: true,
  );

  setUp(() {
    mockTeacherRepo = MockTeacherRepository();
    mockAuthRepo = MockAuthRepository();

    when(() => mockTeacherRepo.getMyAssignments())
        .thenAnswer((_) async => [testAssignment]);
    when(() => mockTeacherRepo.getMySessions())
        .thenAnswer((_) async => [testSession]);
    when(() => mockTeacherRepo.getClassStudents('c1'))
        .thenAnswer((_) async => [testStudent]);
    when(() => mockTeacherRepo.getSessionAttendances('sess-1'))
        .thenAnswer((_) async => []);

    teacherProvider = TeacherProvider(teacherRepository: mockTeacherRepo);
    authProvider = AuthProvider(authRepository: mockAuthRepo);
    when(() => mockAuthRepo.signIn(email: any(named: 'email'), password: any(named: 'password')))
        .thenAnswer((_) async => teacherProfile);
  });

  testWidgets('TeacherHomeScreen displays sessions and opens RollCallScreen',
      (WidgetTester tester) async {
    await authProvider.signIn(email: 'prof@test.tn', password: '123');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<TeacherProvider>.value(value: teacherProvider),
        ],
        child: const MaterialApp(
          home: TeacherHomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Espace Enseignant'), findsOneWidget);
    expect(find.text('Développement Flutter'), findsOneWidget);
    expect(find.textContaining('DSI3-A'), findsOneWidget);
    expect(find.text('Planifiée'), findsOneWidget);

    // Tap on session to open Roll Call
    await tester.tap(find.text('Développement Flutter'));
    await tester.pumpAndSettle();

    expect(find.byType(RollCallScreen), findsOneWidget);
    expect(find.text('Faire l\'appel'), findsOneWidget);
    expect(find.text('Aziz Etudiant'), findsOneWidget);
    expect(find.text('Ouvrir l\'appel'), findsOneWidget);
  });

  testWidgets('RollCallScreen allows marking student as present',
      (WidgetTester tester) async {
    when(
      () => mockTeacherRepo.markAttendance(
        sessionId: 'sess-1',
        studentId: 'st1',
        status: 'present',
      ),
    ).thenAnswer(
      (_) async => const AttendanceEntity(
        id: 'att-1',
        sessionId: 'sess-1',
        studentId: 'st1',
        status: 'present',
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<TeacherProvider>.value(value: teacherProvider),
        ],
        child: MaterialApp(
          home: RollCallScreen(session: testSession),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Aziz Etudiant'), findsOneWidget);

    // Tap "Présent"
    await tester.tap(find.byKey(const Key('btn_present_st1')));
    await tester.pumpAndSettle();

    verify(
      () => mockTeacherRepo.markAttendance(
        sessionId: 'sess-1',
        studentId: 'st1',
        status: 'present',
      ),
    ).called(1);

    // Tap CSV export button
    expect(find.byKey(const Key('export_csv_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('export_csv_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Export CSV généré et copié dans le presse-papiers !'), findsOneWidget);
  });

  testWidgets(
      'Create session dialog shows inline validation error when overlapping an existing session',
      (WidgetTester tester) async {
    await authProvider.signIn(email: 'prof@test.tn', password: '123');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<TeacherProvider>.value(value: teacherProvider),
        ],
        child: const MaterialApp(
          home: TeacherHomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Open "Nouvelle séance" dialog (defaults to today 08:30 - 10:30, which matches testSession)
    await tester.tap(find.text('Nouvelle séance'));
    await tester.pumpAndSettle();

    expect(find.text('Créer une séance'), findsOneWidget);

    // Tap "Créer" -> inline overlap validation error must appear and dialog stays open
    await tester.tap(find.byKey(const Key('confirm_create_session_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('session_validation_error')), findsOneWidget);
    expect(find.textContaining('Conflit d\'horaire'), findsOneWidget);
    expect(find.text('Créer une séance'), findsOneWidget);
  });
}

