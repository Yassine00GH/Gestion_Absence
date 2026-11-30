/// Entity representing an assignment of a teacher to a subject and a class.
class TeachingAssignmentEntity {
  final String id;
  final String teacherId;
  final String teacherName;
  final String subjectId;
  final String subjectName;
  final String classId;
  final String className;

  const TeachingAssignmentEntity({
    required this.id,
    required this.teacherId,
    required this.teacherName,
    required this.subjectId,
    required this.subjectName,
    required this.classId,
    required this.className,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TeachingAssignmentEntity &&
        other.id == id &&
        other.teacherId == teacherId &&
        other.subjectId == subjectId &&
        other.classId == classId;
  }

  @override
  int get hashCode => Object.hash(id, teacherId, subjectId, classId);
}

