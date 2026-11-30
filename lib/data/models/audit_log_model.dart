import 'package:projet_absence/domain/entities/audit_log_entity.dart';

class AuditLogModel extends AuditLogEntity {
  const AuditLogModel({
    required super.id,
    super.actorId,
    required super.actorName,
    required super.actorRole,
    required super.action,
    required super.tableName,
    required super.recordId,
    super.oldData,
    super.newData,
    super.description,
    required super.createdAt,
  });

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String,
      actorId: json['actor_id'] as String?,
      actorName: (json['actor_name'] as String?) ?? 'Inconnu',
      actorRole: (json['actor_role'] as String?) ?? 'system',
      action: (json['action'] as String?) ?? 'UNKNOWN',
      tableName: (json['table_name'] as String?) ?? '',
      recordId: (json['record_id'] as String?) ?? '',
      oldData: json['old_data'] != null
          ? Map<String, dynamic>.from(json['old_data'] as Map)
          : null,
      newData: json['new_data'] != null
          ? Map<String, dynamic>.from(json['new_data'] as Map)
          : null,
      description: json['description'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'actor_id': actorId,
      'actor_name': actorName,
      'actor_role': actorRole,
      'action': action,
      'table_name': tableName,
      'record_id': recordId,
      'old_data': oldData,
      'new_data': newData,
      'description': description,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }
}

