import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';

class TeacherAbsenceModel extends TeacherAbsenceEntity {
  const TeacherAbsenceModel({
    required super.id,
    required super.teacherId,
    super.teacherName,
    super.teacherEmail,
    super.sessionId,
    super.subjectName,
    super.className,
    required super.absenceDate,
    required super.deadlineAt,
    required super.status,
    super.justificationReason,
    super.justificationFilePath,
    super.justificationFileUrl,
    super.justifiedAt,
    super.directorComment,
    required super.penaltyAmount,
    required super.penaltyApplied,
    required super.createdAt,
  });

  factory TeacherAbsenceModel.fromJson(
    Map<String, dynamic> json, {
    String? fileUrl,
  }) {
    final teacherMap = json['teacher'] as Map<String, dynamic>? ??
        json['profiles'] as Map<String, dynamic>?;
    final sessionMap = json['sessions'] as Map<String, dynamic>?;
    final subjectMap = sessionMap?['subjects'] as Map<String, dynamic>?;
    final classMap = sessionMap?['classes'] as Map<String, dynamic>?;

    final absenceDate = json['absence_date'] != null
        ? DateTime.parse(json['absence_date'] as String).toLocal()
        : DateTime.now();
    final deadlineAt = json['deadline_at'] != null
        ? DateTime.parse(json['deadline_at'] as String).toLocal()
        : absenceDate.add(const Duration(hours: 24));

    return TeacherAbsenceModel(
      id: json['id'] as String,
      teacherId: json['teacher_id'] as String,
      teacherName: teacherMap?['full_name'] as String?,
      teacherEmail: teacherMap?['email'] as String?,
      sessionId: json['session_id'] as String?,
      subjectName: subjectMap?['name'] as String?,
      className: classMap?['name'] as String?,
      absenceDate: absenceDate,
      deadlineAt: deadlineAt,
      status: (json['status'] as String?) ?? 'unjustified',
      justificationReason: json['justification_reason'] as String?,
      justificationFilePath: json['justification_file_path'] as String?,
      justificationFileUrl: fileUrl,
      justifiedAt: json['justified_at'] != null
          ? DateTime.parse(json['justified_at'] as String).toLocal()
          : null,
      directorComment: json['director_comment'] as String?,
      penaltyAmount: (json['penalty_amount'] as num?)?.toDouble() ?? 50.0,
      penaltyApplied: (json['penalty_applied'] as bool?) ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
    );
  }
}
