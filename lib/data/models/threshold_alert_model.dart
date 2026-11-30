import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';

class ThresholdAlertModel extends ThresholdAlertEntity {
  const ThresholdAlertModel({
    required super.studentId,
    required super.studentName,
    required super.studentEmail,
    super.className,
    required super.unjustifiedAbsences,
    required super.configuredThreshold,
  });

  factory ThresholdAlertModel.fromJson(Map<String, dynamic> json) {
    return ThresholdAlertModel(
      studentId: json['student_id'] as String,
      studentName: (json['student_name'] as String?) ?? 'Étudiant',
      studentEmail: (json['student_email'] as String?) ?? '',
      className: json['class_name'] as String?,
      unjustifiedAbsences: (json['unjustified_absences'] as num?)?.toInt() ?? 0,
      configuredThreshold: (json['configured_threshold'] as num?)?.toInt() ?? 3,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'student_id': studentId,
      'student_name': studentName,
      'student_email': studentEmail,
      'class_name': className,
      'unjustified_absences': unjustifiedAbsences,
      'configured_threshold': configuredThreshold,
    };
  }
}

