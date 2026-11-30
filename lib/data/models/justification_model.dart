import 'package:projet_absence/domain/entities/justification_entity.dart';

class JustificationModel extends JustificationEntity {
  const JustificationModel({
    required super.id,
    required super.attendanceId,
    required super.studentId,
    super.studentName,
    super.subjectName,
    super.sessionDate,
    required super.reason,
    super.filePath,
    super.fileUrl,
    required super.status,
    super.reviewedBy,
    super.teacherComment,
    super.directorComment,
    super.escalatedAt,
    super.directorReviewedBy,
    super.directorReviewedAt,
    required super.createdAt,
  });

  factory JustificationModel.fromJson(
    Map<String, dynamic> json, {
    String? fileUrl,
  }) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    final attendance = json['attendances'] as Map<String, dynamic>?;
    final session = attendance?['sessions'] as Map<String, dynamic>?;
    final subject = session?['subjects'] as Map<String, dynamic>?;

    DateTime? sessionDate;
    if (session?['starts_at'] != null) {
      sessionDate = DateTime.tryParse(session!['starts_at'] as String)?.toLocal();
    }

    DateTime? escalatedAt;
    if (json['escalated_at'] != null) {
      escalatedAt = DateTime.tryParse(json['escalated_at'] as String)?.toLocal();
    }

    DateTime? directorReviewedAt;
    if (json['director_reviewed_at'] != null) {
      directorReviewedAt =
          DateTime.tryParse(json['director_reviewed_at'] as String)?.toLocal();
    }

    return JustificationModel(
      id: json['id'] as String,
      attendanceId: json['attendance_id'] as String,
      studentId: json['student_id'] as String,
      studentName: profile?['full_name'] as String?,
      subjectName: subject?['name'] as String?,
      sessionDate: sessionDate,
      reason: json['reason'] as String,
      filePath: json['file_path'] as String?,
      fileUrl: fileUrl,
      status: (json['status'] as String?) ?? 'pending',
      reviewedBy: json['reviewed_by'] as String?,
      teacherComment: json['teacher_comment'] as String?,
      directorComment: json['director_comment'] as String?,
      escalatedAt: escalatedAt,
      directorReviewedBy: json['director_reviewed_by'] as String?,
      directorReviewedAt: directorReviewedAt,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'attendance_id': attendanceId,
      'student_id': studentId,
      'reason': reason,
      'file_path': filePath,
      'status': status,
      if (reviewedBy != null) 'reviewed_by': reviewedBy,
      if (teacherComment != null) 'teacher_comment': teacherComment,
      if (directorComment != null) 'director_comment': directorComment,
      if (escalatedAt != null) 'escalated_at': escalatedAt!.toIso8601String(),
      if (directorReviewedBy != null)
        'director_reviewed_by': directorReviewedBy,
      if (directorReviewedAt != null)
        'director_reviewed_at': directorReviewedAt!.toIso8601String(),
    };
  }
}

