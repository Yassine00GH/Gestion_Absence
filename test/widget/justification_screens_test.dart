import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/repositories/justification_repository.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:projet_absence/presentation/screens/teacher/teacher_justifications_screen.dart';
import 'package:provider/provider.dart';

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
    subjectName: 'Développement Flutter',
    reason: 'Maladie avec certificat médical',
    status: 'pending',
    createdAt: now,
  );

  setUp(() {
    mockRepository = MockJustificationRepository();
    when(() => mockRepository.getTeacherPendingJustifications())
        .thenAnswer((_) async => [testJustification]);

    provider = JustificationProvider(justificationRepository: mockRepository);
  });

  testWidgets(
      'TeacherJustificationsScreen lists pending justifications and accepts them',
      (WidgetTester tester) async {
    when(
      () => mockRepository.reviewJustification(
        justificationId: 'justif-1',
        accept: true,
        studentId: 'st-1',
        sessionInfo: any(named: 'sessionInfo'),
      ),
    ).thenAnswer(
      (_) async => testJustification.copyWith(status: 'accepted'),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<JustificationProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: TeacherJustificationsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Justificatifs en attente'), findsOneWidget);
    expect(find.text('Aziz Etudiant'), findsOneWidget);
    expect(find.textContaining('Maladie avec certificat'), findsOneWidget);
    expect(find.text('Accepter'), findsOneWidget);
    expect(find.text('Refuser'), findsOneWidget);

    // Click Accept
    await tester.tap(find.text('Accepter'));
    await tester.pumpAndSettle();

    verify(
      () => mockRepository.reviewJustification(
        justificationId: 'justif-1',
        accept: true,
        studentId: 'st-1',
        sessionInfo: any(named: 'sessionInfo'),
      ),
    ).called(1);
  });

  testWidgets(
      'TeacherJustificationsScreen opens attachment preview dialog when attachment is tapped',
      (WidgetTester tester) async {
    final withAttachment = JustificationEntity(
      id: 'justif-2',
      attendanceId: 'att-2',
      studentId: 'st-1',
      studentName: 'Aziz Etudiant',
      subjectName: 'Développement Flutter',
      reason: 'Certificat médical',
      filePath: 'st-1/certificat_medical.pdf',
      fileUrl: 'https://example.supabase.co/storage/v1/object/sign/justifications/st-1/certificat_medical.pdf?token=abc',
      status: 'pending',
      createdAt: now,
    );

    when(() => mockRepository.getTeacherPendingJustifications())
        .thenAnswer((_) async => [withAttachment]);

    await tester.pumpWidget(
      ChangeNotifierProvider<JustificationProvider>.value(
        value: provider,
        child: const MaterialApp(
          home: TeacherJustificationsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byKey(const Key('attachment_preview_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('attachment_preview_button')));
    await tester.pumpAndSettle();

    expect(find.text('Pièce justificative'), findsOneWidget);
    expect(find.text('certificat_medical.pdf'), findsOneWidget);
    expect(find.text('Ouvrir le fichier (PDF / Navigateur)'), findsOneWidget);
  });
}

