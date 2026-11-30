import 'package:intl/intl.dart';

/// Entity representing an immutable audit log record created by database triggers.
class AuditLogEntity {
  final String id;
  final String? actorId;
  final String actorName;
  final String actorRole;
  final String action; // 'INSERT', 'UPDATE', 'DELETE'
  final String tableName;
  final String recordId;
  final Map<String, dynamic>? oldData;
  final Map<String, dynamic>? newData;
  final String? description;
  final DateTime createdAt;

  const AuditLogEntity({
    required this.id,
    this.actorId,
    required this.actorName,
    required this.actorRole,
    required this.action,
    required this.tableName,
    required this.recordId,
    this.oldData,
    this.newData,
    this.description,
    required this.createdAt,
  });

  String get actionLabelFr {
    switch (action.toUpperCase()) {
      case 'INSERT':
        return 'Création';
      case 'UPDATE':
        return 'Modification';
      case 'DELETE':
        return 'Suppression';
      default:
        return action;
    }
  }

  String get tableLabelFr {
    switch (tableName.toLowerCase()) {
      case 'attendances':
        return 'Présence';
      case 'justifications':
        return 'Justificatif / Réclamation';
      case 'teacher_absences':
        return 'Absence enseignant';
      case 'sessions':
        return 'Séance de cours';
      case 'profiles':
        return 'Compte utilisateur';
      default:
        return tableName;
    }
  }

  String get actorRoleFr {
    switch (actorRole.toLowerCase()) {
      case 'student':
        return 'Étudiant';
      case 'teacher':
        return 'Enseignant';
      case 'director':
        return 'Directeur';
      default:
        return actorRole;
    }
  }

  String get formattedDate =>
      DateFormat('dd/MM/yyyy HH:mm:ss').format(createdAt);
}

