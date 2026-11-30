import 'package:intl/intl.dart';

/// Entity representing an attendance record for a student in a session.
class AttendanceEntity {
  final String id;
  final String sessionId;
  final String studentId;
  final String? studentName;
  final String status; // 'present', 'absent', 'late'
  final double? lat;
  final double? lng;
  final String? markedBy;
  final DateTime? createdAt;
  final String validationStatus; // 'auto_declared', 'validated', 'corrected'
  final String? validatedBy;
  final DateTime? validatedAt;

  const AttendanceEntity({
    required this.id,
    required this.sessionId,
    required this.studentId,
    this.studentName,
    required this.status,
    this.lat,
    this.lng,
    this.markedBy,
    this.createdAt,
    this.validationStatus = 'validated',
    this.validatedBy,
    this.validatedAt,
  });

  bool get isAutoDeclared => validationStatus == 'auto_declared';
  bool get isValidated => validationStatus == 'validated';
  bool get isCorrected => validationStatus == 'corrected';

  String get statusLabelFr {
    switch (status) {
      case 'present':
        return 'Présent';
      case 'absent':
        return 'Absent';
      case 'late':
        return 'Retard';
      default:
        return status;
    }
  }

  String get validationStatusLabelFr {
    switch (validationStatus) {
      case 'auto_declared':
        return 'Auto-déclaré (en attente)';
      case 'validated':
        return 'Validé par l\'enseignant';
      case 'corrected':
        return 'Corrigé par l\'enseignant';
      default:
        return validationStatus;
    }
  }

  String? get formattedValidationDate => validatedAt != null
      ? DateFormat('dd/MM HH:mm').format(validatedAt!)
      : null;

  AttendanceEntity copyWith({
    String? id,
    String? sessionId,
    String? studentId,
    String? studentName,
    String? status,
    double? lat,
    double? lng,
    String? markedBy,
    DateTime? createdAt,
    String? validationStatus,
    String? validatedBy,
    DateTime? validatedAt,
  }) {
    return AttendanceEntity(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      studentId: studentId ?? this.studentId,
      studentName: studentName ?? this.studentName,
      status: status ?? this.status,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      markedBy: markedBy ?? this.markedBy,
      createdAt: createdAt ?? this.createdAt,
      validationStatus: validationStatus ?? this.validationStatus,
      validatedBy: validatedBy ?? this.validatedBy,
      validatedAt: validatedAt ?? this.validatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AttendanceEntity &&
        other.id == id &&
        other.sessionId == sessionId &&
        other.studentId == studentId &&
        other.status == status &&
        other.validationStatus == validationStatus;
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, studentId, status, validationStatus);
}
