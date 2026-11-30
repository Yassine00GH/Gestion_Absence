import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';

class TeachingAssignmentModel extends TeachingAssignmentEntity {
  const TeachingAssignmentModel({
    required super.id,
    required super.teacherId,
    required super.teacherName,
    required super.subjectId,
    required super.subjectName,
    required super.classId,
    required super.className,
  });

  factory TeachingAssignmentModel.fromJson(Map<String, dynamic> json) {
    final teacher = json['profiles'] as Map<String, dynamic>?;
    final subject = json['subjects'] as Map<String, dynamic>?;
    final classObj = json['classes'] as Map<String, dynamic>?;

    return TeachingAssignmentModel(
      id: json['id'] as String,
      teacherId: json['teacher_id'] as String,
      teacherName: (teacher?['full_name'] as String?) ?? 'Enseignant',
      subjectId: json['subject_id'] as String,
      subjectName: (subject?['name'] as String?) ?? 'Matière',
      classId: json['class_id'] as String,
      className: (classObj?['name'] as String?) ?? 'Classe',
    );
  }
}

