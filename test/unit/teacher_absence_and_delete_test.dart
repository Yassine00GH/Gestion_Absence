import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/repositories/teacher_absence_repository.dart';
import 'package:projet_absence/domain/repositories/teacher_repository.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_provider.dart';

class MockTeacherRepository extends Mock implements TeacherRepository {}

class MockTeacherAbsenceRepository extends Mock
    implements TeacherAbsenceRepository {}

void main() {
  group('TeacherProvider.deleteSession', () {
    late MockTeacherRepository mockTeacherRepo;
    late TeacherProvider provider;

    setUp(() {
      mockTeacherRepo = MockTeacherRepository();
      provider = TeacherProvider(teacherRepository: mockTeacherRepo);
    });

    test('removes deleted session from sessions list', () async {
      final now = DateTime.now();
      provider.setSessionsForTesting([
        SessionEntity(
          id: 's-1',
          classId: 'c1',
          className: 'DSI3-A',
          subjectId: 'sub1',
          subjectName: 'Flutter',
          teacherId: 't1',
          startsAt: now,
          endsAt: now.add(const Duration(hours: 2)),
          status: 'planned',
        ),
      ]);

      when(() => mockTeacherRepo.deleteSession('s-1'))
          .thenAnswer((_) async {});

      final ok = await provider.deleteSession('s-1');

      expect(ok, isTrue);
      expect(provider.sessions, isEmpty);
      verify(() => mockTeacherRepo.deleteSession('s-1')).called(1);
    });
  });

  group('TeacherAbsenceEntity 24h deadline & financial penalty', () {
    test('canTeacherJustify is true within 24h and not penalized', () {
      final now = DateTime.now();
      final abs = TeacherAbsenceEntity(
        id: 'ta-1',
        teacherId: 't1',
        teacherName: 'Prof Ghorbel',
        absenceDate: now,
        deadlineAt: now.add(const Duration(hours: 24)),
        status: 'unjustified',
        penaltyAmount: 50,
        penaltyApplied: false,
        createdAt: now,
      );

      expect(abs.canTeacherJustify, isTrue);
      expect(abs.isPenalized, isFalse);
      expect(abs.isDeadlineExpired, isFalse);
    });

    test('expired 24h unjustified absence automatically flags financial penalty', () {
      final past = DateTime.now().subtract(const Duration(hours: 25));
      final abs = TeacherAbsenceEntity(
        id: 'ta-2',
        teacherId: 't1',
        absenceDate: past,
        deadlineAt: past.add(const Duration(hours: 24)),
        status: 'unjustified',
        penaltyAmount: 75,
        penaltyApplied: false,
        createdAt: past,
      );

      expect(abs.canTeacherJustify, isFalse);
      expect(abs.isDeadlineExpired, isTrue);
      expect(abs.isPenalized, isTrue);
    });
  });

  group('TeacherAbsenceProvider', () {
    late MockTeacherAbsenceRepository mockRepo;
    late TeacherAbsenceProvider provider;

    setUp(() {
      mockRepo = MockTeacherAbsenceRepository();
      provider = TeacherAbsenceProvider(repository: mockRepo);
    });

    test('records absence, submits justification and reviews with penalty', () async {
      final now = DateTime.now();
      final created = TeacherAbsenceEntity(
        id: 'ta-1',
        teacherId: 't1',
        teacherName: 'Prof Ghorbel',
        absenceDate: now,
        deadlineAt: now.add(const Duration(hours: 24)),
        status: 'unjustified',
        penaltyAmount: 60,
        penaltyApplied: false,
        createdAt: now,
      );

      when(
        () => mockRepo.recordTeacherAbsence(
          teacherId: 't1',
          absenceDate: now,
          penaltyAmount: 60,
          sessionId: null,
          directorComment: null,
        ),
      ).thenAnswer((_) async => created);

      final recorded = await provider.recordTeacherAbsence(
        teacherId: 't1',
        absenceDate: now,
        penaltyAmount: 60,
      );

      expect(recorded, isTrue);
      expect(provider.allAbsences.length, 1);
      expect(provider.totalAppliedPenalties, 0.0);

      final rejected = created.copyWith(
        status: 'rejected',
        penaltyApplied: true,
        directorComment: 'Justificatif insuffisant',
      );
      when(
        () => mockRepo.reviewTeacherJustification(
          absenceId: 'ta-1',
          accept: false,
          teacherId: 't1',
          penaltyAmount: 60,
          directorComment: 'Justificatif insuffisant',
        ),
      ).thenAnswer((_) async => rejected);

      final reviewed = await provider.reviewTeacherJustification(
        absenceId: 'ta-1',
        accept: false,
        teacherId: 't1',
        penaltyAmount: 60,
        directorComment: 'Justificatif insuffisant',
      );

      expect(reviewed, isTrue);
      expect(provider.allAbsences.first.isPenalized, isTrue);
      expect(provider.totalAppliedPenalties, 60.0);
    });
  });
}
