import 'package:projet_absence/domain/entities/student_stat_entity.dart';

class StudentSubjectStatModel extends StudentSubjectStatEntity {
  const StudentSubjectStatModel({
    required super.subjectId,
    required super.subjectName,
    required super.totalSessions,
    required super.absentCount,
    required super.unjustifiedAbsentCount,
    required super.absenceRatePercent,
  });

  factory StudentSubjectStatModel.fromJson(Map<String, dynamic> json) {
    return StudentSubjectStatModel(
      subjectId: json['subject_id'] as String,
      subjectName: (json['subject_name'] as String?) ?? 'Matière',
      totalSessions: (json['total_sessions'] as num?)?.toInt() ?? 0,
      absentCount: (json['absent_count'] as num?)?.toInt() ?? 0,
      unjustifiedAbsentCount:
          (json['unjustified_absent_count'] as num?)?.toInt() ?? 0,
      absenceRatePercent:
          (json['absence_rate_percent'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

