import 'dart:math' as math;

import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';

enum AiRiskLevel { low, moderate, high }

enum GpsAnomalySeverity { normal, medium, high }

/// Predictive elimination risk output for a student.
class StudentRiskPrediction {
  final String studentId;
  final String studentName;
  final String className;
  final int riskScore; // 0..100
  final AiRiskLevel level;
  final int totalAbsences;
  final int unjustifiedAbsences;
  final double averageAbsenceRate;
  final int remainingBeforeThreshold;
  final String? worstSubject;
  final String summaryFr;

  const StudentRiskPrediction({
    required this.studentId,
    required this.studentName,
    required this.className,
    required this.riskScore,
    required this.level,
    required this.totalAbsences,
    required this.unjustifiedAbsences,
    required this.averageAbsenceRate,
    required this.remainingBeforeThreshold,
    this.worstSubject,
    required this.summaryFr,
  });

  String get levelLabelFr {
    switch (level) {
      case AiRiskLevel.high:
        return 'Risque Critique';
      case AiRiskLevel.moderate:
        return 'Risque Modéré';
      case AiRiskLevel.low:
        return 'Risque Faible';
    }
  }
}

/// Personalized AI advice displayed in the Student Absences screen.
class PersonalAiInsight {
  final int riskScore;
  final AiRiskLevel level;
  final String headlineFr;
  final String adviceFr;
  final String? focusSubject;

  const PersonalAiInsight({
    required this.riskScore,
    required this.level,
    required this.headlineFr,
    required this.adviceFr,
    this.focusSubject,
  });

  String get levelLabelFr {
    switch (level) {
      case AiRiskLevel.high:
        return 'Risque Élevé';
      case AiRiskLevel.moderate:
        return 'Vigilance';
      case AiRiskLevel.low:
        return 'Situation Saine';
    }
  }
}

/// GPS anti-fraud evaluation for a single attendance record.
class GpsAnomalyResult {
  final String studentId;
  final GpsAnomalySeverity severity;
  final double? distanceMeters;
  final String badgeLabelFr;
  final String explanationFr;

  const GpsAnomalyResult({
    required this.studentId,
    required this.severity,
    this.distanceMeters,
    required this.badgeLabelFr,
    required this.explanationFr,
  });

  bool get isSuspicious => severity != GpsAnomalySeverity.normal;
}

/// Session-wide GPS anti-fraud summary.
class SessionFraudReport {
  final Map<String, GpsAnomalyResult> resultsByStudent;
  final int suspiciousCount;
  final int verifiedCount;
  final double? referenceLat;
  final double? referenceLng;

  const SessionFraudReport({
    required this.resultsByStudent,
    required this.suspiciousCount,
    required this.verifiedCount,
    this.referenceLat,
    this.referenceLng,
  });
}

/// Response returned by the local Director Mini-AI Assistant.
class AiAssistantReply {
  final String text;
  final String? copyableDraft;

  const AiAssistantReply({
    required this.text,
    this.copyableDraft,
  });
}

/// Pure Dart Mini-AI Engine combining:
/// 1. Predictive elimination risk scoring
/// 2. GPS anti-fraud anomaly detection (Haversine distance + spatial centroid)
/// 3. Local NLP Director Assistant
class MiniAiService {
  const MiniAiService._();

  static const double highRiskDistanceMeters = 200.0;
  static const double mediumRiskDistanceMeters = 100.0;

  // ===========================================================================
  // 1. SCORE IA PRÉDICTIF DE RISQUE D'ÉLIMINATION
  // ===========================================================================

  static List<StudentRiskPrediction> predictStudentRisks({
    required List<Map<String, dynamic>> globalStats,
    required List<ThresholdAlertEntity> thresholdAlerts,
    required int absenceThreshold,
  }) {
    final safeThreshold = absenceThreshold <= 0 ? 3 : absenceThreshold;
    final byStudent = <String, _StudentAccumulator>{};

    for (final row in globalStats) {
      final studentId = (row['student_id'] as String?) ?? '';
      if (studentId.isEmpty) continue;

      final studentName = (row['student_name'] as String?) ?? 'Étudiant';
      final className = (row['class_name'] as String?) ?? 'Non assignée';
      final subjectName = (row['subject_name'] as String?) ?? 'Matière';
      final absent = (row['absent_count'] as num?)?.toInt() ?? 0;
      final unjustified =
          (row['unjustified_absent_count'] as num?)?.toInt() ?? absent;
      final rate = (row['absence_rate_percent'] as num?)?.toDouble() ?? 0.0;

      final acc = byStudent.putIfAbsent(
        studentId,
        () => _StudentAccumulator(
          studentId: studentId,
          studentName: studentName,
          className: className,
        ),
      );
      acc.totalAbsences += absent;
      acc.unjustifiedAbsences += unjustified;
      acc.rates.add(rate);
      if (rate > acc.worstSubjectRate) {
        acc.worstSubjectRate = rate;
        acc.worstSubject = subjectName;
      }
    }

    // Merge threshold alerts in case a student exists only in alerts view
    for (final alert in thresholdAlerts) {
      final acc = byStudent.putIfAbsent(
        alert.studentId,
        () => _StudentAccumulator(
          studentId: alert.studentId,
          studentName: alert.studentName,
          className: alert.className ?? 'Non assignée',
        ),
      );
      if (alert.unjustifiedAbsences > acc.unjustifiedAbsences) {
        acc.unjustifiedAbsences = alert.unjustifiedAbsences;
      }
      if (alert.unjustifiedAbsences > acc.totalAbsences) {
        acc.totalAbsences = alert.unjustifiedAbsences;
      }
    }

    final predictions = <StudentRiskPrediction>[];
    for (final acc in byStudent.values) {
      final avgRate = acc.rates.isEmpty
          ? (acc.unjustifiedAbsences >= safeThreshold ? 30.0 : 0.0)
          : acc.rates.reduce((a, b) => a + b) / acc.rates.length;

      final thresholdRatio = acc.unjustifiedAbsences / safeThreshold;
      double rawScore =
          (thresholdRatio * 55.0).clamp(0.0, 62.0) +
          (avgRate * 0.65).clamp(0.0, 28.0) +
          (acc.worstSubjectRate >= 25.0 ? 10.0 : 0.0);

      if (acc.unjustifiedAbsences >= safeThreshold) {
        rawScore = math.max(rawScore, 80.0);
      }
      final score = rawScore.round().clamp(0, 100);

      final AiRiskLevel level;
      if (score >= 70) {
        level = AiRiskLevel.high;
      } else if (score >= 40) {
        level = AiRiskLevel.moderate;
      } else {
        level = AiRiskLevel.low;
      }

      final remaining = math.max(0, safeThreshold - acc.unjustifiedAbsences);
      final String summary;
      if (remaining == 0) {
        summary =
            'Seuil critique atteint (${acc.unjustifiedAbsences}/$safeThreshold) — risque d\'élimination immédiat.';
      } else if (remaining == 1) {
        summary =
            'Alerte prédictive : 1 seule absence non justifiée supplémentaire déclenchera l\'alerte critique.';
      } else {
        summary =
            'Marge estimée : $remaining absences avant seuil (taux moyen ${avgRate.toStringAsFixed(1)}%).';
      }

      predictions.add(
        StudentRiskPrediction(
          studentId: acc.studentId,
          studentName: acc.studentName,
          className: acc.className,
          riskScore: score,
          level: level,
          totalAbsences: acc.totalAbsences,
          unjustifiedAbsences: acc.unjustifiedAbsences,
          averageAbsenceRate: double.parse(avgRate.toStringAsFixed(1)),
          remainingBeforeThreshold: remaining,
          worstSubject: acc.worstSubject,
          summaryFr: summary,
        ),
      );
    }

    predictions.sort((a, b) => b.riskScore.compareTo(a.riskScore));
    return predictions;
  }

  static PersonalAiInsight predictPersonalInsight({
    required List<StudentSubjectStatEntity> subjectStats,
    required double overallAbsenceRate,
    required int totalAbsences,
    int absenceThreshold = 3,
  }) {
    if (subjectStats.isEmpty && totalAbsences == 0) {
      return const PersonalAiInsight(
        riskScore: 5,
        level: AiRiskLevel.low,
        headlineFr: 'Assiduité exemplaire',
        adviceFr:
            'Aucune absence détectée. Continuez sur cette lancée pour maintenir un dossier parfait.',
      );
    }

    StudentSubjectStatEntity? worst;
    int totalUnjustified = 0;
    for (final s in subjectStats) {
      totalUnjustified += s.unjustifiedAbsentCount;
      if (worst == null || s.absenceRatePercent > worst.absenceRatePercent) {
        worst = s;
      }
    }
    if (totalUnjustified == 0 && totalAbsences > 0) {
      totalUnjustified = totalAbsences;
    }

    final safeThreshold = absenceThreshold <= 0 ? 3 : absenceThreshold;
    double rawScore =
        ((totalUnjustified / safeThreshold) * 55.0).clamp(0.0, 62.0) +
        (overallAbsenceRate * 0.7).clamp(0.0, 28.0) +
        ((worst?.absenceRatePercent ?? 0) >= 25.0 ? 10.0 : 0.0);
    if (totalUnjustified >= safeThreshold) {
      rawScore = math.max(rawScore, 80.0);
    }
    final score = rawScore.round().clamp(0, 100);
    final remaining = math.max(0, safeThreshold - totalUnjustified);

    if (score >= 70) {
      return PersonalAiInsight(
        riskScore: score,
        level: AiRiskLevel.high,
        headlineFr: 'Risque d\'élimination élevé ($score%)',
        focusSubject: worst?.subjectName,
        adviceFr: remaining == 0
            ? 'Vous avez atteint le seuil critique ($totalUnjustified/$safeThreshold absences non justifiées). Déposez un justificatif rapidement${worst != null ? ' surtout en ${worst.subjectName}' : ''}.'
            : 'Il ne vous reste que $remaining absence avant le seuil critique. Ne manquez plus ${worst != null ? 'le module ${worst.subjectName}' : 'vos prochaines séances'}.',
      );
    }

    if (score >= 40) {
      return PersonalAiInsight(
        riskScore: score,
        level: AiRiskLevel.moderate,
        headlineFr: 'Vigilance recommandée ($score%)',
        focusSubject: worst?.subjectName,
        adviceFr:
            'Taux global à ${overallAbsenceRate.toStringAsFixed(1)}%. ${worst != null ? 'Surveillez particulièrement ${worst.subjectName} (${worst.absenceRatePercent}%). ' : ''}Marge restante : $remaining absence(s) non justifiée(s).',
      );
    }

    return PersonalAiInsight(
      riskScore: score,
      level: AiRiskLevel.low,
      headlineFr: 'Assiduité maîtrisée ($score%)',
      focusSubject: worst?.subjectName,
      adviceFr:
          'Votre risque d\'élimination reste faible. Pensez à justifier toute absence imprévue pour rester en sécurité.',
    );
  }

  // ===========================================================================
  // 2. IA ANTI-FRAUDE GPS (DISTANCE HAVERSINE & DÉTECTION D'ANOMALIES)
  // ===========================================================================

  /// Returns great-circle distance in meters between two WGS84 coordinates.
  static double calculateDistanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  static String formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.round()} m';
  }

  /// Analyzes all attendance check-ins for a session to flag GPS anomalies:
  /// - Uses [referenceLat]/[referenceLng] (teacher classroom GPS) if available,
  ///   otherwise computes the median spatial centroid from students who sent GPS.
  static SessionFraudReport analyzeSessionAnomalies({
    required Map<String, AttendanceEntity> attendances,
    double? referenceLat,
    double? referenceLng,
  }) {
    double? refLat = referenceLat;
    double? refLng = referenceLng;

    // Fallback reference: median coordinates of students who checked in with GPS
    if (refLat == null || refLng == null) {
      final lats = <double>[];
      final lngs = <double>[];
      for (final att in attendances.values) {
        if (att.lat != null && att.lng != null) {
          lats.add(att.lat!);
          lngs.add(att.lng!);
        }
      }
      if (lats.length >= 2) {
        lats.sort();
        lngs.sort();
        refLat = lats[lats.length ~/ 2];
        refLng = lngs[lngs.length ~/ 2];
      }
    }

    final results = <String, GpsAnomalyResult>{};
    int suspicious = 0;
    int verified = 0;

    for (final entry in attendances.entries) {
      final studentId = entry.key;
      final att = entry.value;

      // Only check present / late check-ins for GPS spoofing/distance
      if (att.status == 'absent') continue;

      if (att.lat == null || att.lng == null) {
        if (att.isAutoDeclared) {
          suspicious++;
          results[studentId] = GpsAnomalyResult(
            studentId: studentId,
            severity: GpsAnomalySeverity.medium,
            badgeLabelFr: 'IA : GPS absent',
            explanationFr:
                'Pointage auto-déclaré sans position GPS : vérifiez visuellement la présence.',
          );
        }
        continue;
      }

      if (refLat != null && refLng != null) {
        final distance =
            calculateDistanceMeters(refLat, refLng, att.lat!, att.lng!);
        if (distance > highRiskDistanceMeters) {
          suspicious++;
          results[studentId] = GpsAnomalyResult(
            studentId: studentId,
            severity: GpsAnomalySeverity.high,
            distanceMeters: distance,
            badgeLabelFr: 'Anomalie IA (${formatDistance(distance)})',
            explanationFr:
                'Pointage effectué à ${formatDistance(distance)} de la salle (> 200 m).',
          );
        } else if (distance > mediumRiskDistanceMeters) {
          suspicious++;
          results[studentId] = GpsAnomalyResult(
            studentId: studentId,
            severity: GpsAnomalySeverity.medium,
            distanceMeters: distance,
            badgeLabelFr: 'Zone limite (${formatDistance(distance)})',
            explanationFr:
                'Pointage en périphérie du campus (${formatDistance(distance)}).',
          );
        } else {
          verified++;
          results[studentId] = GpsAnomalyResult(
            studentId: studentId,
            severity: GpsAnomalySeverity.normal,
            distanceMeters: distance,
            badgeLabelFr: 'GPS vérifié (${formatDistance(distance)})',
            explanationFr: 'Position cohérente avec la salle de cours.',
          );
        }
      }
    }

    return SessionFraudReport(
      resultsByStudent: results,
      suspiciousCount: suspicious,
      verifiedCount: verified,
      referenceLat: refLat,
      referenceLng: refLng,
    );
  }

  // ===========================================================================
  // 3. MINI ASSISTANT CHATBOT IA POUR LE DIRECTEUR
  // ===========================================================================

  static AiAssistantReply answerDirectorQuery({
    required String query,
    required List<ClassEntity> classes,
    required List<Profile> profiles,
    required List<ThresholdAlertEntity> thresholdAlerts,
    required List<Map<String, dynamic>> globalStats,
    required int absenceThreshold,
    required List<JustificationEntity> escalatedJustifications,
    required List<TeacherAbsenceEntity> teacherAbsences,
    List<SubjectEntity> subjects = const [],
    List<TeachingAssignmentEntity> assignments = const [],
  }) {
    final normalized = _normalize(query.trim());
    final predictions = predictStudentRisks(
      globalStats: globalStats,
      thresholdAlerts: thresholdAlerts,
      absenceThreshold: absenceThreshold,
    );
    final classMap = {for (final c in classes) c.id: c.name};

    // 0a. Conversational greetings / thanks / help
    if (_matchesExactOrShort(normalized, [
      'bonjour',
      'salut',
      'bonsoir',
      'hello',
      'hi',
      'coucou',
      'salam',
      'ca va',
      'comment ca va',
    ])) {
      return const AiAssistantReply(
        text:
            'Bonjour ! Comment puis-je vous aider aujourd\'hui ?\nVous pouvez me demander des infos sur un étudiant ou un enseignant précis (par son nom), une classe, une matière, les risques d\'élimination, les sanctions de 24h ou la rédaction d\'un avertissement.\n\nAstuce : cliquez sur l\'icône ⚙️ en haut à droite pour connecter une clé gratuite Gemini ou Groq et discuter librement sur n\'importe quel sujet !',
      );
    }

    if (_matchesExactOrShort(normalized, ['merci', 'ok', 'daccord', 'super', 'parfait'])) {
      return const AiAssistantReply(
        text:
            'Avec plaisir ! N\'hésitez pas si vous avez une autre question sur vos étudiants, enseignants ou classes.',
      );
    }

    if (_matchesAny(normalized, ['aide', 'help', 'que peux tu', 'tu peux faire', 'commande'])) {
      return const AiAssistantReply(
        text:
            'Voici des exemples de questions que vous pouvez me poser :\n'
            '• "Infos sur [nom d\'un étudiant ou enseignant]"\n'
            '• "Étudiants de la classe [nom de classe]"\n'
            '• "Qui enseigne [matière] ?"\n'
            '• "Combien d\'étudiants / enseignants / classes ?"\n'
            '• "Qui risque l\'élimination ?"\n'
            '• "Sanctions enseignants"\n'
            '• "Comptes en attente"\n'
            '• "Rédige un avertissement pour [nom]"',
      );
    }

    // 1. Draft warning letter / email
    if (_matchesAny(normalized, [
      'redige',
      'email',
      'mail',
      'lettre',
      'avertissement',
      'message',
      'convocation',
    ])) {
      StudentRiskPrediction? target;
      for (final p in predictions) {
        final nameNorm = _normalize(p.studentName);
        if (nameNorm.isNotEmpty &&
            normalized.contains(nameNorm.split(' ').first)) {
          target = p;
          break;
        }
      }
      target ??= predictions.isNotEmpty ? predictions.first : null;

      if (target == null) {
        return const AiAssistantReply(
          text:
              'Aucun étudiant n\'a d\'absence enregistrée pour le moment. Dès qu\'une alerte apparaîtra, je pourrai rédiger un avertissement officiel personnalisé.',
        );
      }

      final draft = '''Objet : Avertissement d'assiduité — ${target.studentName} (${target.className})

Bonjour ${target.studentName},

Notre suivi d'assiduité indique actuellement ${target.unjustifiedAbsences} absence(s) non justifiée(s) (score de risque IA : ${target.riskScore}%, seuil fixé à $absenceThreshold absences)${target.worstSubject != null ? ', notamment dans le module ${target.worstSubject}' : ''}.

Nous vous invitons à régulariser votre situation en déposant vos justificatifs depuis l'application et à vous présenter à la direction dans les plus brefs délais afin d'éviter toute sanction disciplinaire ou élimination.

Cordialement,
La Direction.''';

      return AiAssistantReply(
        text:
            'Voici un modèle d\'avertissement prêt à envoyer pour ${target.studentName} (${target.className}, risque IA ${target.riskScore}%) :',
        copyableDraft: draft,
      );
    }

    // 2. Dynamic lookup by specific PERSON name (student or teacher)
    Profile? matchedProfile;
    for (final p in profiles) {
      final fullNorm = _normalize(p.fullName);
      final emailPrefix = _normalize(p.email.split('@').first);
      final tokens = fullNorm.split(RegExp(r'\s+')).where((t) => t.length >= 3);
      if ((fullNorm.length >= 3 && normalized.contains(fullNorm)) ||
          (emailPrefix.length >= 3 && normalized.contains(emailPrefix)) ||
          tokens.any((t) => _containsWord(normalized, t))) {
        matchedProfile = p;
        break;
      }
    }

    if (matchedProfile != null) {
      final p = matchedProfile;
      if (p.role == UserRole.student) {
        final pred =
            predictions.where((x) => x.studentId == p.id).firstOrNull;
        final stStats =
            globalStats.where((r) => r['student_id'] == p.id).toList();
        final clsName = classMap[p.classId] ?? 'Non affecté';
        final buf = StringBuffer()
          ..writeln('Fiche IA Étudiant : ${p.fullName}')
          ..writeln('• Email : ${p.email}')
          ..writeln('• Classe : $clsName')
          ..writeln(
              '• Compte : ${p.isActive ? 'Actif' : 'En attente d\'activation (désactivé)'}');
        if (pred != null) {
          buf
            ..writeln(
                '• Risque IA : ${pred.riskScore}% (${pred.levelLabelFr})')
            ..writeln(
                '• Absences non justifiées : ${pred.unjustifiedAbsences} / seuil $absenceThreshold')
            ..writeln('• Analyse : ${pred.summaryFr}');
        } else {
          buf.writeln('• Absences : aucune absence enregistrée pour le moment.');
        }
        if (stStats.isNotEmpty) {
          buf.writeln('\nDétail par matière :');
          for (final r in stStats) {
            buf.writeln(
                '- ${r['subject_name']} : ${r['absent_count']} abs. / ${r['total_sessions']} séances (${r['absence_rate_percent']}%)');
          }
        }
        return AiAssistantReply(text: buf.toString().trim());
      } else if (p.role == UserRole.teacher) {
        final tAssign = assignments.where((a) => a.teacherId == p.id).toList();
        final tAbs = teacherAbsences.where((a) => a.teacherId == p.id).toList();
        final penalized = tAbs.where((a) => a.isPenalized).toList();
        final totalDt =
            penalized.fold<double>(0.0, (s, a) => s + a.penaltyAmount);
        final buf = StringBuffer()
          ..writeln('Fiche IA Enseignant : ${p.fullName}')
          ..writeln('• Email : ${p.email}')
          ..writeln(
              '• Compte : ${p.isActive ? 'Actif' : 'En attente d\'activation'}')
          ..writeln(
              '• Affectations (${tAssign.length}) : ${tAssign.isEmpty ? 'Aucune' : tAssign.map((a) => '${a.subjectName} (${a.className})').join(', ')}')
          ..writeln(
              '• Absences enseignant : ${tAbs.length} (sanctions appliquées : ${penalized.length}, retenue totale : ${totalDt.toStringAsFixed(0)} DT)');
        return AiAssistantReply(text: buf.toString().trim());
      }
    }

    // 3. Dynamic lookup by specific CLASS name
    ClassEntity? matchedClass;
    for (final c in classes) {
      final cNorm = _normalize(c.name);
      if (cNorm.length >= 2 && normalized.contains(cNorm)) {
        matchedClass = c;
        break;
      }
    }

    if (matchedClass != null) {
      final c = matchedClass;
      final clsStudents = profiles
          .where((p) => p.role == UserRole.student && p.classId == c.id)
          .toList();
      final clsAssign = assignments.where((a) => a.classId == c.id).toList();
      final clsStats =
          globalStats.where((r) => r['class_name'] == c.name).toList();
      final avgRate = clsStats.isEmpty
          ? 0.0
          : clsStats.fold<double>(
                  0.0,
                  (s, r) =>
                      s + ((r['absence_rate_percent'] as num?)?.toDouble() ?? 0.0),
                ) /
              clsStats.length;

      final buf = StringBuffer()
        ..writeln('Analyse IA de la classe ${c.name} :')
        ..writeln('• Étudiants affectés : ${clsStudents.length}')
        ..writeln('• Taux moyen d\'absence : ${avgRate.toStringAsFixed(1)}%');
      if (clsStudents.isNotEmpty) {
        buf.writeln(
            '• Liste étudiants : ${clsStudents.take(10).map((s) => s.fullName).join(', ')}');
      }
      if (clsAssign.isNotEmpty) {
        buf.writeln(
            '• Cours / Enseignants : ${clsAssign.map((a) => '${a.subjectName} (${a.teacherName})').join(', ')}');
      }
      return AiAssistantReply(text: buf.toString().trim());
    }

    // 4. Dynamic lookup by specific SUBJECT name
    SubjectEntity? matchedSubject;
    for (final s in subjects) {
      final sNorm = _normalize(s.name);
      final codeNorm = s.code != null ? _normalize(s.code!) : '';
      if ((sNorm.length >= 3 && normalized.contains(sNorm)) ||
          (codeNorm.length >= 3 && normalized.contains(codeNorm)) ||
          sNorm
              .split(RegExp(r'\s+'))
              .where((w) => w.length >= 5)
              .any((w) => normalized.contains(w))) {
        matchedSubject = s;
        break;
      }
    }

    if (matchedSubject != null) {
      final s = matchedSubject;
      final sAssign = assignments.where((a) => a.subjectId == s.id).toList();
      final sStats =
          globalStats.where((r) => r['subject_name'] == s.name).toList();
      final avg = sStats.isEmpty
          ? 0.0
          : sStats.fold<double>(
                  0.0,
                  (sum, r) =>
                      sum +
                      ((r['absence_rate_percent'] as num?)?.toDouble() ?? 0.0),
                ) /
              sStats.length;
      final buf = StringBuffer()
        ..writeln('Analyse IA de la matière ${s.name} :')
        ..writeln(
            '• Enseignants affectés : ${sAssign.isEmpty ? 'Aucun' : sAssign.map((a) => '${a.teacherName} (${a.className})').join(', ')}')
        ..writeln('• Taux moyen d\'absence : ${avg.toStringAsFixed(1)}%');
      return AiAssistantReply(text: buf.toString().trim());
    }

    // 5. Teacher absences & financial salary penalties
    if (_matchesAny(normalized, [
      'enseignant',
      'prof',
      'salaire',
      'sanction',
      'penalite',
      'retenue',
      'financier',
      '24h',
    ])) {
      final total = teacherAbsences.length;
      final penalized = teacherAbsences.where((a) => a.isPenalized).toList();
      final pending = teacherAbsences.where((a) => a.isPending).length;
      final awaiting24h =
          teacherAbsences.where((a) => a.canTeacherJustify).length;
      final totalDt =
          penalized.fold<double>(0.0, (sum, a) => sum + a.penaltyAmount);

      if (total == 0) {
        final teachers =
            profiles.where((p) => p.role == UserRole.teacher).toList();
        return AiAssistantReply(
          text:
              'Vous avez ${teachers.length} enseignant(s) (${teachers.map((t) => t.fullName).join(', ')}). Aucune absence enseignant n\'est enregistrée pour le moment.',
        );
      }

      final buf = StringBuffer()
        ..writeln('Bilan IA des absences enseignants :')
        ..writeln('• Total enregistrées : $total')
        ..writeln('• Dans le délai 24h (à justifier) : $awaiting24h')
        ..writeln('• Justificatifs en attente de décision : $pending')
        ..writeln(
            '• Sanctions financières appliquées : ${penalized.length} (Total : ${totalDt.toStringAsFixed(0)} DT)');

      if (penalized.isNotEmpty) {
        buf.writeln('\nEnseignants sanctionnés :');
        for (final p in penalized.take(4)) {
          buf.writeln(
              '- ${p.teacherName ?? 'Enseignant'} : -${p.penaltyAmount.toStringAsFixed(0)} DT (${p.statusLabelFr})');
        }
      }

      return AiAssistantReply(text: buf.toString().trim());
    }

    // 6. Accounts awaiting activation
    if (_matchesAny(normalized, [
      'attente',
      'activer',
      'activation',
      'desactive',
      'compte',
      'nouveau',
      'inscription',
    ])) {
      final pending = profiles.where((p) => !p.isActive).toList();
      if (pending.isEmpty) {
        return AiAssistantReply(
          text:
              'Tous les comptes (${profiles.length} utilisateurs) sont actuellement actifs. Aucun compte n\'attend votre activation.',
        );
      }
      final buf = StringBuffer()
        ..writeln(
            '${pending.length} compte(s) en attente d\'activation dans l\'onglet Comptes :');
      for (final p in pending.take(6)) {
        buf.writeln('- ${p.fullName} (${p.role.labelFr}) • ${p.email}');
      }
      return AiAssistantReply(text: buf.toString().trim());
    }

    // 7. Threshold / Settings
    if (_matchesAny(normalized, ['seuil', 'limite', 'regle'])) {
      return AiAssistantReply(
        text:
            'Le seuil critique actuel est fixé à $absenceThreshold absences non justifiées (modifiable dans l\'onglet Stats). Pour les enseignants, le délai de justification est de 24h avant sanction financière sur salaire.',
      );
    }

    // 8. Counts ("combien...")
    if (_matchesAny(normalized, ['combien', 'nombre', 'liste'])) {
      final studentsCount =
          profiles.where((p) => p.role == UserRole.student).length;
      final teachersCount =
          profiles.where((p) => p.role == UserRole.teacher).length;
      if (normalized.contains('matiere') || normalized.contains('module')) {
        return AiAssistantReply(
          text:
              'Il y a ${subjects.length} matière(s) : ${subjects.map((s) => s.name).join(', ')}.',
        );
      }
      if (normalized.contains('classe')) {
        return AiAssistantReply(
          text:
              'Il y a ${classes.length} classe(s) : ${classes.map((c) => c.name).join(', ')}.',
        );
      }
      return AiAssistantReply(
        text:
            'Effectifs actuels :\n• $studentsCount étudiant(s)\n• $teachersCount enseignant(s)\n• ${classes.length} classe(s)\n• ${subjects.length} matière(s)\n• ${assignments.length} affectation(s)',
      );
    }

    // 9. Class ranking / worst class
    if (_matchesAny(normalized, [
      'classe',
      'pire',
      'meilleur',
      'classement',
      'module',
      'matiere',
      'taux',
    ])) {
      if (globalStats.isEmpty) {
        return AiAssistantReply(
          text:
              'Vous avez ${classes.length} classe(s) configurée(s) (${classes.map((c) => c.name).join(', ')}), mais aucune statistique d\'absence n\'est encore disponible.',
        );
      }
      final byClass = <String, List<double>>{};
      for (final row in globalStats) {
        final cls = (row['class_name'] as String?) ?? 'Non assignée';
        final rate = (row['absence_rate_percent'] as num?)?.toDouble() ?? 0.0;
        byClass.putIfAbsent(cls, () => []).add(rate);
      }
      final ranked = byClass.entries.map((e) {
        final avg = e.value.reduce((a, b) => a + b) / e.value.length;
        return MapEntry(e.key, avg);
      }).toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final buf = StringBuffer()
        ..writeln('Classement IA des classes par taux moyen d\'absence :');
      for (int i = 0; i < ranked.length; i++) {
        final medal = i == 0 ? '🔴' : (ranked[i].value >= 20 ? '🟠' : '🟢');
        buf.writeln(
            '$medal ${i + 1}. ${ranked[i].key} — ${ranked[i].value.toStringAsFixed(1)}%');
      }
      return AiAssistantReply(text: buf.toString().trim());
    }

    // 10. Escalated justifications / disputes
    if (_matchesAny(normalized, [
      'litige',
      'arbitrage',
      'reclamation',
      'escalad',
      'justificatif',
    ])) {
      if (escalatedJustifications.isEmpty) {
        return const AiAssistantReply(
          text:
              'Aucune réclamation étudiante n\'est actuellement en attente d\'arbitrage.',
        );
      }
      final buf = StringBuffer()
        ..writeln(
            '${escalatedJustifications.length} réclamation(s) escaladée(s) attendent votre décision dans l\'onglet Arbitrage :');
      for (final j in escalatedJustifications.take(5)) {
        buf.writeln(
            '- ${j.studentName ?? 'Étudiant'} (${j.subjectName ?? 'Séance'}) : "${j.reason}"');
      }
      return AiAssistantReply(text: buf.toString().trim());
    }

    // 11. Predictive elimination risks / alerts
    if (_matchesAny(normalized, [
      'risque',
      'elimination',
      'alerte',
      'critique',
      'predict',
      'etudiant',
      'absent',
    ])) {
      if (predictions.isEmpty) {
        return AiAssistantReply(
          text:
              'Aucun étudiant à risque détecté pour l\'instant (seuil configuré : $absenceThreshold absences non justifiées).',
        );
      }
      final highRisk =
          predictions.where((p) => p.level == AiRiskLevel.high).length;
      final buf = StringBuffer()
        ..writeln(
            'Analyse prédictive IA (${predictions.length} étudiant(s) suivi(s), $highRisk en risque critique) :');
      for (final p in predictions.take(5)) {
        final icon = p.level == AiRiskLevel.high
            ? '🔴'
            : p.level == AiRiskLevel.moderate
                ? '🟠'
                : '🟢';
        buf.writeln(
            '$icon ${p.studentName} (${p.className}) — Risque ${p.riskScore}% : ${p.summaryFr}');
      }
      return AiAssistantReply(text: buf.toString().trim());
    }

    // 12. Executive briefing / unknown free-form question in local mode
    final studentsCount =
        profiles.where((p) => p.role == UserRole.student).length;
    final teachersCount =
        profiles.where((p) => p.role == UserRole.teacher).length;
    final pendingAccounts = profiles.where((p) => !p.isActive).length;
    final highRiskCount =
        predictions.where((p) => p.level == AiRiskLevel.high).length;
    final teacherPenalties = teacherAbsences
        .where((a) => a.isPenalized)
        .fold<double>(0.0, (sum, a) => sum + a.penaltyAmount);

    final isSummaryAsk =
        _matchesAny(normalized, ['resume', 'bilan', 'synthese', 'stat', 'global', 'general']);

    final buf = StringBuffer();
    if (!isSummaryAsk) {
      buf.writeln(
          'En mode local hors-ligne, je réponds surtout aux questions liées à vos données (noms d\'étudiants, classes, matières, risques, sanctions). Pour une conversation 100% libre, connectez une clé gratuite Gemini ou Groq via l\'icône ⚙️ en haut à droite.\n');
    }
    buf
      ..writeln('Synthèse IA de votre établissement :')
      ..writeln(
          '• Utilisateurs : $studentsCount étudiant(s), $teachersCount enseignant(s), ${classes.length} classe(s)')
      ..writeln('• Comptes en attente d\'activation : $pendingAccounts')
      ..writeln(
          '• Étudiants en risque critique IA : $highRiskCount (seuil : $absenceThreshold abs.)')
      ..writeln('• Réclamations en arbitrage : ${escalatedJustifications.length}')
      ..writeln(
          '• Absences enseignants : ${teacherAbsences.length} (retenues : ${teacherPenalties.toStringAsFixed(0)} DT)');

    if (predictions.isNotEmpty) {
      final top = predictions.first;
      buf.writeln(
          '\nPriorité IA : surveiller ${top.studentName} (${top.className}, risque ${top.riskScore}%).');
    }

    return AiAssistantReply(text: buf.toString().trim());
  }

  static bool _matchesExactOrShort(String text, List<String> phrases) {
    final cleaned = text.replaceAll(RegExp(r'[^a-z0-9\s]'), '').trim();
    for (final p in phrases) {
      if (cleaned == p || cleaned.startsWith('$p ')) return true;
    }
    return false;
  }

  static bool _containsWord(String haystack, String word) {
    return RegExp('(^|\\W)${RegExp.escape(word)}(\$|\\W)').hasMatch(haystack);
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u')
        .replaceAll('ç', 'c');
  }

  static bool _matchesAny(String text, List<String> keywords) {
    for (final k in keywords) {
      if (text.contains(k)) return true;
    }
    return false;
  }
}

class _StudentAccumulator {
  final String studentId;
  final String studentName;
  final String className;
  int totalAbsences = 0;
  int unjustifiedAbsences = 0;
  final List<double> rates = [];
  String? worstSubject;
  double worstSubjectRate = -1.0;

  _StudentAccumulator({
    required this.studentId,
    required this.studentName,
    required this.className,
  });
}
