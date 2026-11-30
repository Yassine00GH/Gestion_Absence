import 'package:flutter_test/flutter_test.dart';
import 'package:projet_absence/core/services/llm_chat_service.dart';
import 'package:projet_absence/core/services/mini_ai_service.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';

void main() {
  group('MiniAiService - Predictive Elimination Risk', () {
    test('ranks high-risk students above low-risk students with accurate scores', () {
      final predictions = MiniAiService.predictStudentRisks(
        globalStats: [
          {
            'student_id': 's1',
            'student_name': 'Mrabet',
            'class_name': 'DSI3-A',
            'subject_name': 'Flutter',
            'absent_count': 3,
            'unjustified_absent_count': 3,
            'absence_rate_percent': 60.0,
          },
          {
            'student_id': 's2',
            'student_name': 'Sami',
            'class_name': 'DSI3-A',
            'subject_name': 'Flutter',
            'absent_count': 0,
            'unjustified_absent_count': 0,
            'absence_rate_percent': 0.0,
          },
        ],
        thresholdAlerts: const [
          ThresholdAlertEntity(
            studentId: 's1',
            studentName: 'Mrabet',
            studentEmail: 'mrabet@gmail.com',
            className: 'DSI3-A',
            unjustifiedAbsences: 3,
            configuredThreshold: 3,
          ),
        ],
        absenceThreshold: 3,
      );

      expect(predictions.length, 2);
      expect(predictions.first.studentName, 'Mrabet');
      expect(predictions.first.level, AiRiskLevel.high);
      expect(predictions.first.riskScore, greaterThanOrEqualTo(80));
      expect(predictions.last.studentName, 'Sami');
      expect(predictions.last.level, AiRiskLevel.low);
    });

    test('computes personalized student advice', () {
      final insight = MiniAiService.predictPersonalInsight(
        subjectStats: const [
          StudentSubjectStatEntity(
            subjectId: 'sub1',
            subjectName: 'Flutter',
            totalSessions: 4,
            absentCount: 2,
            unjustifiedAbsentCount: 2,
            absenceRatePercent: 50.0,
          ),
        ],
        overallAbsenceRate: 50.0,
        totalAbsences: 2,
        absenceThreshold: 3,
      );

      expect(insight.level, AiRiskLevel.high);
      expect(insight.focusSubject, 'Flutter');
      expect(insight.adviceFr, contains('Flutter'));
    });
  });

  group('MiniAiService - GPS Anti-Fraud Anomaly Detection', () {
    test('detects out-of-zone check-in (>200m), missing GPS, and verified check-in', () {
      // Classroom reference: Tunis ISET approx (36.8065, 10.1815)
      const refLat = 36.8065;
      const refLng = 10.1815;

      final report = MiniAiService.analyzeSessionAnomalies(
        referenceLat: refLat,
        referenceLng: refLng,
        attendances: const {
          'st_ok': AttendanceEntity(
            id: 'a1',
            sessionId: 'sess1',
            studentId: 'st_ok',
            status: 'present',
            lat: 36.80655, // ~5m away
            lng: 10.18152,
            validationStatus: 'auto_declared',
          ),
          'st_far': AttendanceEntity(
            id: 'a2',
            sessionId: 'sess1',
            studentId: 'st_far',
            status: 'present',
            lat: 36.8200, // ~1.5 km away!
            lng: 10.1815,
            validationStatus: 'auto_declared',
          ),
          'st_nogps': AttendanceEntity(
            id: 'a3',
            sessionId: 'sess1',
            studentId: 'st_nogps',
            status: 'present',
            validationStatus: 'auto_declared',
          ),
        },
      );

      expect(report.verifiedCount, 1);
      expect(report.suspiciousCount, 2);
      expect(
        report.resultsByStudent['st_ok']?.severity,
        GpsAnomalySeverity.normal,
      );
      expect(
        report.resultsByStudent['st_far']?.severity,
        GpsAnomalySeverity.high,
      );
      expect(
        report.resultsByStudent['st_nogps']?.severity,
        GpsAnomalySeverity.medium,
      );
    });
  });

  group('MiniAiService - Director Local AI Assistant', () {
    test('answers teacher penalty, pending accounts, and warning draft queries', () {
      final now = DateTime.now();
      final classes = [const ClassEntity(id: 'c1', name: 'DSI3-A')];
      final profiles = [
        const Profile(
          id: 'u1',
          email: 'nouveau@iset.tn',
          fullName: 'Nouveau Etudiant',
          role: UserRole.student,
          isActive: false,
        ),
      ];
      final globalStats = [
        {
          'student_id': 's1',
          'student_name': 'Mrabet',
          'class_name': 'DSI3-A',
          'subject_name': 'Flutter',
          'absent_count': 3,
          'unjustified_absent_count': 3,
          'absence_rate_percent': 75.0,
        },
      ];
      final teacherAbsences = [
        TeacherAbsenceEntity(
          id: 'ta1',
          teacherId: 't1',
          teacherName: 'Prof Ghorbel',
          absenceDate: now.subtract(const Duration(hours: 30)),
          deadlineAt: now.subtract(const Duration(hours: 6)),
          status: 'penalized',
          penaltyAmount: 50,
          penaltyApplied: true,
          createdAt: now.subtract(const Duration(hours: 30)),
        ),
      ];

      final penaltyReply = MiniAiService.answerDirectorQuery(
        query: 'Sanctions enseignants',
        classes: classes,
        profiles: profiles,
        thresholdAlerts: const [],
        globalStats: globalStats,
        absenceThreshold: 3,
        escalatedJustifications: const [],
        teacherAbsences: teacherAbsences,
      );
      expect(penaltyReply.text, contains('50 DT'));
      expect(penaltyReply.text, contains('Prof Ghorbel'));

      final pendingReply = MiniAiService.answerDirectorQuery(
        query: 'Comptes en attente',
        classes: classes,
        profiles: profiles,
        thresholdAlerts: const [],
        globalStats: globalStats,
        absenceThreshold: 3,
        escalatedJustifications: const [],
        teacherAbsences: teacherAbsences,
      );
      expect(pendingReply.text, contains('Nouveau Etudiant'));

      final draftReply = MiniAiService.answerDirectorQuery(
        query: 'Rédige un avertissement',
        classes: classes,
        profiles: profiles,
        thresholdAlerts: const [],
        globalStats: globalStats,
        absenceThreshold: 3,
        escalatedJustifications: const [],
        teacherAbsences: teacherAbsences,
      );
      expect(draftReply.copyableDraft, isNotNull);
      expect(draftReply.copyableDraft, contains('Mrabet'));

      final studentLookup = MiniAiService.answerDirectorQuery(
        query: 'Quel est le statut de Nouveau Etudiant ?',
        classes: classes,
        profiles: profiles,
        thresholdAlerts: const [],
        globalStats: globalStats,
        absenceThreshold: 3,
        escalatedJustifications: const [],
        teacherAbsences: teacherAbsences,
        subjects: const [SubjectEntity(id: 'sub1', name: 'Flutter', code: 'FLUT')],
      );
      expect(studentLookup.text, contains('Fiche IA Étudiant'));
      expect(studentLookup.text, contains('Nouveau Etudiant'));

      final classLookup = MiniAiService.answerDirectorQuery(
        query: 'Parle moi de DSI3-A',
        classes: classes,
        profiles: profiles,
        thresholdAlerts: const [],
        globalStats: globalStats,
        absenceThreshold: 3,
        escalatedJustifications: const [],
        teacherAbsences: teacherAbsences,
      );
      expect(classLookup.text, contains('DSI3-A'));
    });

    test('LlmChatService detects Gemini, Groq, OpenRouter keys and builds context', () {
      expect(LlmChatService.detectProvider('AIzaSyTestKey123'), LlmProvider.gemini);
      expect(LlmChatService.detectProvider('gsk_testKey123'), LlmProvider.groq);
      expect(LlmChatService.detectProvider('sk-or-v1-test'), LlmProvider.openRouter);
      expect(LlmChatService.detectProvider(''), LlmProvider.none);

      final ctx = LlmChatService.buildInstitutionContext(
        classes: const [ClassEntity(id: 'c1', name: 'DSI3-A')],
        subjects: const [SubjectEntity(id: 's1', name: 'Flutter', code: 'FLUT')],
        assignments: const [],
        profiles: const [],
        thresholdAlerts: const [],
        globalStats: const [],
        absenceThreshold: 3,
        escalatedJustifications: const [],
        teacherAbsences: const [],
      );
      expect(ctx, contains('DSI3-A'));
      expect(ctx, contains('Flutter'));
      expect(ctx, contains('Seuil critique'));
    });
  });
}
