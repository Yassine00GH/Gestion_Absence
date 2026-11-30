/// Entity representing a class session scheduled by a teacher.
class SessionEntity {
  final String id;
  final String classId;
  final String className;
  final String subjectId;
  final String subjectName;
  final String teacherId;
  final String? teacherName;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status; // 'planned', 'open', 'closed'

  const SessionEntity({
    required this.id,
    required this.classId,
    required this.className,
    required this.subjectId,
    required this.subjectName,
    required this.teacherId,
    this.teacherName,
    required this.startsAt,
    required this.endsAt,
    required this.status,
  });

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'closed';
  bool get isPlanned => status == 'planned';

  String get statusLabelFr {
    switch (status) {
      case 'open':
        return 'Appel en cours';
      case 'closed':
        return 'Clôturée';
      case 'planned':
      default:
        return 'Planifiée';
    }
  }

  SessionEntity copyWith({
    String? id,
    String? classId,
    String? className,
    String? subjectId,
    String? subjectName,
    String? teacherId,
    String? teacherName,
    DateTime? startsAt,
    DateTime? endsAt,
    String? status,
  }) {
    return SessionEntity(
      id: id ?? this.id,
      classId: classId ?? this.classId,
      className: className ?? this.className,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SessionEntity &&
        other.id == id &&
        other.classId == classId &&
        other.subjectId == subjectId &&
        other.teacherId == teacherId &&
        other.startsAt == startsAt &&
        other.endsAt == endsAt &&
        other.status == status;
  }

  @override
  int get hashCode => Object.hash(
        id,
        classId,
        subjectId,
        teacherId,
        startsAt,
        endsAt,
        status,
      );
}

