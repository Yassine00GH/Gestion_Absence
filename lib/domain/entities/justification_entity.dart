/// Entity representing an absence justification submitted by a student.
class JustificationEntity {
  final String id;
  final String attendanceId;
  final String studentId;
  final String? studentName;
  final String? subjectName;
  final DateTime? sessionDate;
  final String reason;
  final String? filePath;
  final String? fileUrl;
  final String status; // 'pending', 'accepted', 'rejected', 'escalated', 'director_accepted', 'director_rejected'
  final String? reviewedBy;
  final String? teacherComment;
  final String? directorComment;
  final DateTime? escalatedAt;
  final String? directorReviewedBy;
  final DateTime? directorReviewedAt;
  final DateTime createdAt;

  const JustificationEntity({
    required this.id,
    required this.attendanceId,
    required this.studentId,
    this.studentName,
    this.subjectName,
    this.sessionDate,
    required this.reason,
    this.filePath,
    this.fileUrl,
    required this.status,
    this.reviewedBy,
    this.teacherComment,
    this.directorComment,
    this.escalatedAt,
    this.directorReviewedBy,
    this.directorReviewedAt,
    required this.createdAt,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';
  bool get isEscalated => status == 'escalated';
  bool get isDirectorAccepted => status == 'director_accepted';
  bool get isDirectorRejected => status == 'director_rejected';
  bool get canEscalate => status == 'rejected';

  String get statusLabelFr {
    switch (status) {
      case 'accepted':
        return 'Accepté';
      case 'rejected':
        return 'Refusé';
      case 'escalated':
        return 'Escaladé au directeur';
      case 'director_accepted':
        return 'Validé par la direction';
      case 'director_rejected':
        return 'Rejeté par la direction';
      case 'pending':
      default:
        return 'En attente';
    }
  }

  JustificationEntity copyWith({
    String? id,
    String? attendanceId,
    String? studentId,
    String? studentName,
    String? subjectName,
    DateTime? sessionDate,
    String? reason,
    String? filePath,
    String? fileUrl,
    String? status,
    String? reviewedBy,
    String? teacherComment,
    String? directorComment,
    DateTime? escalatedAt,
    String? directorReviewedBy,
    DateTime? directorReviewedAt,
    DateTime? createdAt,
  }) {
    return JustificationEntity(
      id: id ?? this.id,
      attendanceId: attendanceId ?? this.attendanceId,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      subjectName: subjectName ?? this.subjectName,
      sessionDate: sessionDate ?? this.sessionDate,
      reason: reason ?? this.reason,
      filePath: filePath ?? this.filePath,
      fileUrl: fileUrl ?? this.fileUrl,
      status: status ?? this.status,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      teacherComment: teacherComment ?? this.teacherComment,
      directorComment: directorComment ?? this.directorComment,
      escalatedAt: escalatedAt ?? this.escalatedAt,
      directorReviewedBy: directorReviewedBy ?? this.directorReviewedBy,
      directorReviewedAt: directorReviewedAt ?? this.directorReviewedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is JustificationEntity &&
        other.id == id &&
        other.attendanceId == attendanceId &&
        other.status == status;
  }

  @override
  int get hashCode => Object.hash(id, attendanceId, status);
}

