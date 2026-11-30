import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';
import 'package:projet_absence/domain/repositories/student_repository.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/student_provider.dart';
import 'package:projet_absence/presentation/screens/student/student_home_screen.dart';
import 'package:provider/provider.dart';

class MockStudentRepository extends Mock implements StudentRepository {}
class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockStudentRepository mockStudentRepo;
  late MockAuthRepository mockAuthRepo;
  late StudentProvider studentProvider;
  late AuthProvider authProvider;

  final today = DateTime.now();
  final now = DateTime(today.year, today.month, today.day, 9, 0);
  final testSession = SessionEntity(
    id: 'sess-open',
    classId: 'c1',
    className: 'DSI3-A',
    subjectId: 's1',
    subjectName: 'Architecture SOA',
    teacherId: 't1',
    teacherName: 'Prof. Karim',
    startsAt: now,
    endsAt: now.add(const Duration(hours: 2)),
    status: 'open',
  );

  const studentProfile = Profile(
    id: 'st-1',
    email: 'etudiant@test.tn',
    fullName: 'Aziz Etudiant',
    role: UserRole.student,
    isActive: true,
    classId: 'c1',
  );

  const testStat = StudentSubjectStatEntity(
    subjectId: 's1',
    subjectName: 'Architecture SOA',
    totalSessions: 5,
    absentCount: 1,
    unjustifiedAbsentCount: 1,
    absenceRatePercent: 20.0,
  );

  setUp(() {
    mockStudentRepo = MockStudentRepository();
    mockAuthRepo = MockAuthRepository();

    when(() => mockStudentRepo.getMySchedule())
        .thenAnswer((_) async => [testSession]);
    when(() => mockStudentRepo.getMyAttendances())
        .thenAnswer((_) async => []);
    when(() => mockStudentRepo.getMyAbsenceStats())
        .thenAnswer((_) async => [testStat]);

    studentProvider = StudentProvider(studentRepository: mockStudentRepo);
    authProvider = AuthProvider(authRepository: mockAuthRepo);
    when(() => mockAuthRepo.signIn(email: any(named: 'email'), password: any(named: 'password')))
        .thenAnswer((_) async => studentProfile);
  });

  testWidgets('StudentHomeScreen displays schedule and check-in button for open session',
      (WidgetTester tester) async {
    await authProvider.signIn(email: 'etudiant@test.tn', password: '123');

    when(
      () => mockStudentRepo.checkIn(
        sessionId: 'sess-open',
        lat: any(named: 'lat'),
        lng: any(named: 'lng'),
      ),
    ).thenAnswer(
      (_) async => const AttendanceEntity(
        id: 'att-1',
        sessionId: 'sess-open',
        studentId: 'st-1',
        status: 'present',
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<StudentProvider>.value(value: studentProvider),
        ],
        child: const MaterialApp(
          home: StudentHomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Espace Étudiant'), findsOneWidget);
    expect(find.text('Architecture SOA'), findsOneWidget);
    expect(find.text('Pointer ma présence'), findsOneWidget);

    // Tap check in button
    await tester.tap(find.text('Pointer ma présence'));
    await tester.pumpAndSettle();

    // Verify checked in
    expect(find.text('Présence validée'), findsOneWidget);

    // Switch to Absences tab
    await tester.tap(find.text('Mes Absences'));
    await tester.pumpAndSettle();

    expect(find.text('Taux d\'absence global'), findsOneWidget);
    expect(find.text('20.0%'), findsWidgets);
  });
}

