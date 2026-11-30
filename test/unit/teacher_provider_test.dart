import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/teacher_repository.dart';
import 'package:projet_absence/presentation/providers/teacher_provider.dart';

class MockTeacherRepository extends Mock implements TeacherRepository {}

void main() {
  late MockTeacherRepository mockRepository;
  late TeacherProvider provider;

  final now = DateTime.now();
  final testSession = SessionEntity(
    id: 'sess-1',
    classId: 'c1',
    className: 'DSI3-A',
    subjectId: 's1',
    subjectName: 'Flutter',
    teacherId: 't1',
    startsAt: now,
    endsAt: now.add(const Duration(hours: 2)),
    status: 'planned',
  );

  const testAssignment = TeachingAssignmentEntity(
    id: 'a1',
    teacherId: 't1',
    teacherName: 'Prof Karim',
    subjectId: 's1',
    subjectName: 'Flutter',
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

  const testAttendance = AttendanceEntity(
    id: 'att-1',
    sessionId: 'sess-1',
    studentId: 'st1',
    studentName: 'Aziz Etudiant',
    status: 'present',
  );

  setUp(() {
    mockRepository = MockTeacherRepository();
    provider = TeacherProvider(teacherRepository: mockRepository);
  });

  group('TeacherProvider', () {
    test('loadSessionsAndAssignments loads initial data', () async {
      when(() => mockRepository.getMyAssignments())
          .thenAnswer((_) async => [testAssignment]);
      when(() => mockRepository.getMySessions())
          .thenAnswer((_) async => [testSession]);

      await provider.loadSessionsAndAssignments();

      expect(provider.isLoading, isFalse);
      expect(provider.assignments.length, 1);
      expect(provider.sessions.length, 1);
      expect(provider.errorMessage, isNull);
    });

    test('createSession adds session to provider state', () async {
      when(
        () => mockRepository.createSession(
          classId: 'c1',
          subjectId: 's1',
          startsAt: now,
          endsAt: now.add(const Duration(hours: 2)),
        ),
      ).thenAnswer((_) async => testSession);

      final success = await provider.createSession(
        classId: 'c1',
        subjectId: 's1',
        startsAt: now,
        endsAt: now.add(const Duration(hours: 2)),
      );

      expect(success, isTrue);
      expect(provider.sessions.any((s) => s.id == 'sess-1'), isTrue);
    });

    test('createSession rejects overlapping session at the same time', () async {
      provider.setSessionsForTesting([testSession]);

      // Exact same slot or overlapping slot
      final success = await provider.createSession(
        classId: 'c1',
        subjectId: 's1',
        startsAt: now.add(const Duration(minutes: 30)),
        endsAt: now.add(const Duration(hours: 2, minutes: 30)),
      );

      expect(success, isFalse);
      expect(provider.errorMessage, contains('Conflit d\'horaire'));
      expect(provider.sessions.length, 1);
      verifyNever(
        () => mockRepository.createSession(
          classId: any(named: 'classId'),
          subjectId: any(named: 'subjectId'),
          startsAt: any(named: 'startsAt'),
          endsAt: any(named: 'endsAt'),
        ),
      );
    });

    test('createSession allows adjacent back-to-back session', () async {
      provider.setSessionsForTesting([testSession]);
      final nextStart = now.add(const Duration(hours: 2));
      final nextEnd = now.add(const Duration(hours: 4));
      final nextSession = SessionEntity(
        id: 'sess-2',
        classId: 'c1',
        className: 'DSI3-A',
        subjectId: 's1',
        subjectName: 'Flutter',
        teacherId: 't1',
        startsAt: nextStart,
        endsAt: nextEnd,
        status: 'planned',
      );

      when(
        () => mockRepository.createSession(
          classId: 'c1',
          subjectId: 's1',
          startsAt: nextStart,
          endsAt: nextEnd,
        ),
      ).thenAnswer((_) async => nextSession);

      final success = await provider.createSession(
        classId: 'c1',
        subjectId: 's1',
        startsAt: nextStart,
        endsAt: nextEnd,
      );

      expect(success, isTrue);
      expect(provider.sessions.length, 2);
      expect(provider.errorMessage, isNull);
    });

    test('updateSessionStatus toggles session between open and closed', () async {
      when(
        () => mockRepository.updateSessionStatus(
          sessionId: 'sess-1',
          status: 'open',
        ),
      ).thenAnswer((_) async => testSession.copyWith(status: 'open'));

      provider.setSessionsForTesting([testSession]);
      final success = await provider.setSessionStatus('sess-1', 'open');

      expect(success, isTrue);
      expect(provider.sessions.first.status, 'open');
    });

    test('markAttendance creates or updates student attendance record', () async {
      when(
        () => mockRepository.markAttendance(
          sessionId: 'sess-1',
          studentId: 'st1',
          status: 'present',
        ),
      ).thenAnswer((_) async => testAttendance);

      when(() => mockRepository.getClassStudents('c1'))
          .thenAnswer((_) async => [testStudent]);
      when(() => mockRepository.getSessionAttendances('sess-1'))
          .thenAnswer((_) async => []);

      await provider.loadRollCall('sess-1', 'c1');
      final success = await provider.markAttendance(
        sessionId: 'sess-1',
        studentId: 'st1',
        status: 'present',
      );

      expect(success, isTrue);
      expect(provider.attendances['st1']?.status, 'present');
    });
  });
}

