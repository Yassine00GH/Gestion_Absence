/// Entity representing student absence statistics per subject.
class StudentSubjectStatEntity {
  final String subjectId;
  final String subjectName;
  final int totalSessions;
  final int absentCount;
  final int unjustifiedAbsentCount;
  final double absenceRatePercent;

  const StudentSubjectStatEntity({
    required this.subjectId,
    required this.subjectName,
    required this.totalSessions,
    required this.absentCount,
    required this.unjustifiedAbsentCount,
    required this.absenceRatePercent,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StudentSubjectStatEntity &&
        other.subjectId == subjectId &&
        other.totalSessions == totalSessions &&
        other.absentCount == absentCount;
  }

  @override
  int get hashCode => Object.hash(subjectId, totalSessions, absentCount);
}

