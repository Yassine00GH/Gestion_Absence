import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/app_notification_entity.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/repositories/justification_repository.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';

class MockJustificationRepository extends Mock
    implements JustificationRepository {}

void main() {
  late MockJustificationRepository mockRepository;
  late JustificationProvider provider;

  final now = DateTime.now();
  final testJustification = JustificationEntity(
    id: 'justif-1',
    attendanceId: 'att-1',
    studentId: 'st-1',
    studentName: 'Aziz Etudiant',
    subjectName: 'Flutter',
    reason: 'Rendez-vous médical avec certificat',
    status: 'pending',
    createdAt: now,
  );

  final testNotification = AppNotificationEntity(
    id: 'notif-1',
    userId: 'st-1',
    title: 'Justificatif accepté',
    body: 'Votre absence a été justifiée avec succès.',
    isRead: false,
    createdAt: now,
  );

  setUp(() {
    mockRepository = MockJustificationRepository();
    provider = JustificationProvider(justificationRepository: mockRepository);
  });

  group('JustificationProvider', () {
    test('loadStudentJustifications loads list', () async {
      when(() => mockRepository.getStudentJustifications())
          .thenAnswer((_) async => [testJustification]);

      await provider.loadStudentJustifications();

      expect(provider.isLoading, isFalse);
      expect(provider.studentJustifications.length, 1);
      expect(provider.studentJustifications.first.reason,
          'Rendez-vous médical avec certificat');
    });

    test('submitJustification adds justification to state', () async {
      when(
        () => mockRepository.submitJustification(
          attendanceId: 'att-1',
          reason: 'Certificat médical',
          fileBytes: any(named: 'fileBytes'),
          fileName: any(named: 'fileName'),
        ),
      ).thenAnswer((_) async => testJustification);

      final success = await provider.submitJustification(
        attendanceId: 'att-1',
        reason: 'Certificat médical',
      );

      expect(success, isTrue);
      expect(provider.studentJustifications.any((j) => j.id == 'justif-1'),
          isTrue);
    });

    test('reviewJustification updates status and removes from pending list',
        () async {
      when(
        () => mockRepository.reviewJustification(
          justificationId: 'justif-1',
          accept: true,
          studentId: 'st-1',
          sessionInfo: 'Flutter',
        ),
      ).thenAnswer(
        (_) async => testJustification.copyWith(status: 'accepted'),
      );

      provider.setPendingJustificationsForTesting([testJustification]);

      final success = await provider.reviewJustification(
        justificationId: 'justif-1',
        accept: true,
        studentId: 'st-1',
        sessionInfo: 'Flutter',
      );

      expect(success, isTrue);
      expect(provider.pendingJustifications.isEmpty, isTrue);
    });

    test('loadNotifications and markAsRead updates unread count', () async {
      when(() => mockRepository.getMyNotifications())
          .thenAnswer((_) async => [testNotification]);
      when(() => mockRepository.markNotificationAsRead('notif-1'))
          .thenAnswer((_) async {});

      await provider.loadNotifications();
      expect(provider.notifications.length, 1);
      expect(provider.unreadNotificationsCount, 1);

      await provider.markNotificationAsRead('notif-1');
      expect(provider.unreadNotificationsCount, 0);
    });
  });
}

