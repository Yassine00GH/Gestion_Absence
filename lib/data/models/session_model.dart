import 'package:projet_absence/domain/entities/session_entity.dart';

class SessionModel extends SessionEntity {
  const SessionModel({
    required super.id,
    required super.classId,
    required super.className,
    required super.subjectId,
    required super.subjectName,
    required super.teacherId,
    super.teacherName,
    required super.startsAt,
    required super.endsAt,
    required super.status,
  });

  factory SessionModel.fromJson(Map<String, dynamic> json) {
    final classObj = json['classes'] as Map<String, dynamic>?;
    final subjectObj = json['subjects'] as Map<String, dynamic>?;
    final teacherObj = json['profiles'] as Map<String, dynamic>?;

    return SessionModel(
      id: json['id'] as String,
      classId: json['class_id'] as String,
      className: (classObj?['name'] as String?) ?? 'Classe',
      subjectId: json['subject_id'] as String,
      subjectName: (subjectObj?['name'] as String?) ?? 'Matière',
      teacherId: json['teacher_id'] as String,
      teacherName: teacherObj?['full_name'] as String?,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
      status: (json['status'] as String?) ?? 'planned',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'class_id': classId,
      'subject_id': subjectId,
      'teacher_id': teacherId,
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
      'status': status,
    };
  }
}

