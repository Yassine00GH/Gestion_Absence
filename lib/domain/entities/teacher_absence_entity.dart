/// Domain entity representing a teacher absence with a 24-hour justification deadline
/// and an automatic financial salary penalty if unjustified past the deadline or rejected.
class TeacherAbsenceEntity {
  final String id;
  final String teacherId;
  final String? teacherName;
  final String? teacherEmail;
  final String? sessionId;
  final String? subjectName;
  final String? className;
  final DateTime absenceDate;
  final DateTime deadlineAt;

  /// Allowed values: 'unjustified', 'pending', 'accepted', 'rejected', 'penalized'
  final String status;
  final String? justificationReason;
  final String? justificationFilePath;
  final String? justificationFileUrl;
  final DateTime? justifiedAt;
  final String? directorComment;
  final double penaltyAmount;
  final bool penaltyApplied;
  final DateTime createdAt;

  const TeacherAbsenceEntity({
    required this.id,
    required this.teacherId,
    this.teacherName,
    this.teacherEmail,
    this.sessionId,
    this.subjectName,
    this.className,
    required this.absenceDate,
    required this.deadlineAt,
    required this.status,
    this.justificationReason,
    this.justificationFilePath,
    this.justificationFileUrl,
    this.justifiedAt,
    this.directorComment,
    required this.penaltyAmount,
    required this.penaltyApplied,
    required this.createdAt,
  });

  bool get isUnjustified => status == 'unjustified';
  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isRejected => status == 'rejected';

  /// True when the 24-hour window to justify has elapsed.
  bool get isDeadlineExpired => DateTime.now().isAfter(deadlineAt);

  /// True if the teacher can still submit a justification within the 24-hour window.
  bool get canTeacherJustify => isUnjustified && !isDeadlineExpired;

  /// True when a financial salary penalty applies (expired 24h without justification,
  /// explicitly penalized, or rejected justification).
  bool get isPenalized =>
      status == 'penalized' ||
      penaltyApplied ||
      isRejected ||
      (isUnjustified && isDeadlineExpired);

  Duration get remainingDuration => deadlineAt.difference(DateTime.now());

  String get remainingTimeLabelFr {
    if (isAccepted) return 'Justifiée (aucune sanction)';
    if (isPending) return 'Justificatif soumis dans les temps';
    if (isRejected) {
      return 'Refusée — Retenue de ${penaltyAmount.toStringAsFixed(0)} DT';
    }
    if (isPenalized) {
      return 'Délai 24h dépassé — Retenue de ${penaltyAmount.toStringAsFixed(0)} DT';
    }

    final diff = remainingDuration;
    if (diff.isNegative) {
      return 'Délai 24h expiré';
    }
    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    return 'Reste ${hours}h ${minutes.toString().padLeft(2, '0')}min pour justifier';
  }

  String get statusLabelFr {
    if (isAccepted) return 'Justifiée';
    if (isPending) return 'En attente direction';
    if (isRejected) return 'Refusée (Sanction)';
    if (isPenalized) return 'Sanction financière';
    return 'À justifier (24h)';
  }

  TeacherAbsenceEntity copyWith({
    String? status,
    String? justificationReason,
    String? justificationFilePath,
    String? justificationFileUrl,
    DateTime? justifiedAt,
    String? directorComment,
    double? penaltyAmount,
    bool? penaltyApplied,
  }) {
    return TeacherAbsenceEntity(
      id: id,
      teacherId: teacherId,
      teacherName: teacherName,
      teacherEmail: teacherEmail,
      sessionId: sessionId,
      subjectName: subjectName,
      className: className,
      absenceDate: absenceDate,
      deadlineAt: deadlineAt,
      status: status ?? this.status,
      justificationReason: justificationReason ?? this.justificationReason,
      justificationFilePath:
          justificationFilePath ?? this.justificationFilePath,
      justificationFileUrl: justificationFileUrl ?? this.justificationFileUrl,
      justifiedAt: justifiedAt ?? this.justifiedAt,
      directorComment: directorComment ?? this.directorComment,
      penaltyAmount: penaltyAmount ?? this.penaltyAmount,
      penaltyApplied: penaltyApplied ?? this.penaltyApplied,
      createdAt: createdAt,
    );
  }
}
