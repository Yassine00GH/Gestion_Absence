import 'package:projet_absence/domain/entities/attendance_entity.dart';

class AttendanceModel extends AttendanceEntity {
  const AttendanceModel({
    required super.id,
    required super.sessionId,
    required super.studentId,
    super.studentName,
    required super.status,
    super.lat,
    super.lng,
    super.markedBy,
    super.createdAt,
    super.validationStatus = 'validated',
    super.validatedBy,
    super.validatedAt,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;

    return AttendanceModel(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      studentId: json['student_id'] as String,
      studentName: profile?['full_name'] as String?,
      status: json['status'] as String,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      markedBy: json['marked_by'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : null,
      validationStatus:
          (json['validation_status'] as String?) ?? 'validated',
      validatedBy: json['validated_by'] as String?,
      validatedAt: json['validated_at'] != null
          ? DateTime.parse(json['validated_at'] as String).toLocal()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'session_id': sessionId,
      'student_id': studentId,
      'status': status,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (markedBy != null) 'marked_by': markedBy,
      'validation_status': validationStatus,
      if (validatedBy != null) 'validated_by': validatedBy,
      if (validatedAt != null)
        'validated_at': validatedAt!.toUtc().toIso8601String(),
    };
  }
}
