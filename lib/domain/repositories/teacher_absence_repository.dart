import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';

/// Contract for Teacher Absence management (24h justification deadline & salary penalty).
abstract class TeacherAbsenceRepository {
  Future<int> applyExpiredPenalties();

  Future<List<TeacherAbsenceEntity>> getAllTeacherAbsences();

  Future<List<TeacherAbsenceEntity>> getMyTeacherAbsences();

  Future<TeacherAbsenceEntity> recordTeacherAbsence({
    required String teacherId,
    required DateTime absenceDate,
    required double penaltyAmount,
    String? sessionId,
    String? directorComment,
  });

  Future<TeacherAbsenceEntity> submitTeacherJustification({
    required String absenceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  });

  Future<TeacherAbsenceEntity> reviewTeacherJustification({
    required String absenceId,
    required bool accept,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  });

  Future<TeacherAbsenceEntity> applyFinancialPenalty({
    required String absenceId,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  });

  Future<void> deleteTeacherAbsence(String absenceId);
}
