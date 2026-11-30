import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';
import 'package:projet_absence/domain/repositories/student_repository.dart';
import 'package:projet_absence/presentation/providers/student_provider.dart';

class MockStudentRepository extends Mock implements StudentRepository {}

void main() {
  late MockStudentRepository mockRepository;
  late StudentProvider provider;

  final now = DateTime.now();
  final testSession = SessionEntity(
    id: 'sess-1',
    classId: 'c1',
    className: 'DSI3-A',
    subjectId: 's1',
    subjectName: 'Développement Flutter',
    teacherId: 't1',
    teacherName: 'Prof. Karim',
    startsAt: now,
    endsAt: now.add(const Duration(hours: 2)),
    status: 'open',
  );

  const testAttendance = AttendanceEntity(
    id: 'att-1',
    sessionId: 'sess-1',
    studentId: 'st1',
    status: 'present',
  );

  const testStat = StudentSubjectStatEntity(
    subjectId: 's1',
    subjectName: 'Développement Flutter',
    totalSessions: 10,
    absentCount: 2,
    unjustifiedAbsentCount: 2,
    absenceRatePercent: 20.0,
  );

  setUp(() {
    mockRepository = MockStudentRepository();
    provider = StudentProvider(studentRepository: mockRepository);
  });

  group('StudentProvider', () {
    test('loadDashboard loads schedule, attendances and stats', () async {
      when(() => mockRepository.getMySchedule())
          .thenAnswer((_) async => [testSession]);
      when(() => mockRepository.getMyAttendances())
          .thenAnswer((_) async => [testAttendance]);
      when(() => mockRepository.getMyAbsenceStats())
          .thenAnswer((_) async => [testStat]);

      await provider.loadDashboard();

      expect(provider.isLoading, isFalse);
      expect(provider.schedule.length, 1);
      expect(provider.myAttendances.length, 1);
      expect(provider.subjectStats.length, 1);
      expect(provider.totalAbsences, 2);
      expect(provider.overallAbsenceRate, 20.0);
      expect(provider.errorMessage, isNull);
    });

    test('checkIn success updates attendance for session', () async {
      when(
        () => mockRepository.checkIn(
          sessionId: 'sess-1',
          lat: any(named: 'lat'),
          lng: any(named: 'lng'),
        ),
      ).thenAnswer((_) async => testAttendance);

      provider.setScheduleForTesting([testSession]);
      final success = await provider.checkIn('sess-1');

      expect(success, isTrue);
      expect(provider.hasCheckedIn('sess-1'), isTrue);
      expect(provider.myAttendances['sess-1']?.status, 'present');
    });
  });
}

