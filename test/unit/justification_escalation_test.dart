import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/repositories/justification_repository.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';

class MockJustificationRepository extends Mock implements JustificationRepository {}

void main() {
  group('JustificationEntity Escalation Helpers', () {
    final now = DateTime.now();

    test('canEscalate is true only when status is rejected', () {
      final pending = JustificationEntity(
        id: 'j1',
        attendanceId: 'a1',
        studentId: 's1',
        reason: 'Malade',
        status: 'pending',
        createdAt: now,
      );
      final rejected = JustificationEntity(
        id: 'j2',
        attendanceId: 'a2',
        studentId: 's1',
        reason: 'Malade',
        status: 'rejected',
        teacherComment: 'Certificat illisible',
        createdAt: now,
      );
      final escalated = JustificationEntity(
        id: 'j3',
        attendanceId: 'a3',
        studentId: 's1',
        reason: 'Malade',
        status: 'escalated',
        createdAt: now,
      );

      expect(pending.canEscalate, isFalse);
      expect(rejected.canEscalate, isTrue);
      expect(escalated.canEscalate, isFalse);
      expect(rejected.statusLabelFr, 'Refusé');
      expect(escalated.statusLabelFr, 'Escaladé au directeur');
    });
  });

  group('JustificationProvider Escalation & Director Review', () {
    late MockJustificationRepository mockRepo;
    late JustificationProvider provider;
    final now = DateTime.now();

    setUp(() {
      mockRepo = MockJustificationRepository();
      provider = JustificationProvider(justificationRepository: mockRepo);
    });

    test('escalateJustification calls repository and updates student justification in state', () async {
      final rejected = JustificationEntity(
        id: 'j-rej',
        attendanceId: 'att-1',
        studentId: 'st-1',
        reason: 'Urgence familiale',
        status: 'rejected',
        teacherComment: 'Non justifié',
        createdAt: now,
      );
      final escalated = rejected.copyWith(
        status: 'escalated',
        escalatedAt: now,
      );

      when(() => mockRepo.getStudentJustifications())
          .thenAnswer((_) async => [rejected]);
      when(() => mockRepo.escalateJustification(
            justificationId: 'j-rej',
            studentId: 'st-1',
          )).thenAnswer((_) async => escalated);

      await provider.loadStudentJustifications();
      expect(provider.studentJustifications.first.status, 'rejected');

      final success = await provider.escalateJustification('j-rej');
      expect(success, isTrue);
      expect(provider.studentJustifications.first.status, 'escalated');
      verify(() => mockRepo.escalateJustification(
            justificationId: 'j-rej',
            studentId: 'st-1',
          )).called(1);
    });

    test('directorReviewJustification resolves escalated claim and updates state', () async {
      final escalated = JustificationEntity(
        id: 'j-esc',
        attendanceId: 'att-1',
        studentId: 'st-1',
        reason: 'Urgence familiale',
        status: 'escalated',
        createdAt: now,
      );
      final resolved = escalated.copyWith(
        status: 'director_accepted',
        directorComment: 'Exception accordée',
      );

      when(() => mockRepo.getDirectorPendingJustifications())
          .thenAnswer((_) async => [escalated]);
      when(() => mockRepo.directorReviewJustification(
            justificationId: 'j-esc',
            accept: true,
            studentId: 'st-1',
            directorComment: 'Exception accordée',
          )).thenAnswer((_) async => resolved);

      await provider.loadDirectorEscalatedJustifications();
      expect(provider.directorEscalatedJustifications.length, 1);

      final success = await provider.directorReviewJustification(
        justificationId: 'j-esc',
        accept: true,
        studentId: 'st-1',
        directorComment: 'Exception accordée',
      );

      expect(success, isTrue);
      expect(provider.directorEscalatedJustifications, isEmpty);
    });
  });
}
