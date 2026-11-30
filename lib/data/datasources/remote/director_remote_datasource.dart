import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/attendance_model.dart';
import 'package:projet_absence/data/models/audit_log_model.dart';
import 'package:projet_absence/data/models/class_model.dart';
import 'package:projet_absence/data/models/profile_model.dart';
import 'package:projet_absence/data/models/session_model.dart';
import 'package:projet_absence/data/models/subject_model.dart';
import 'package:projet_absence/data/models/teaching_assignment_model.dart';
import 'package:projet_absence/data/models/threshold_alert_model.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class DirectorRemoteDataSource {
  Future<List<ClassModel>> getClasses();
  Future<ClassModel> createClass(String name);
  Future<void> deleteClass(String id);

  Future<List<SubjectModel>> getSubjects();
  Future<SubjectModel> createSubject({required String name, String? code});
  Future<void> deleteSubject(String id);

  Future<List<TeachingAssignmentModel>> getTeachingAssignments();
  Future<TeachingAssignmentModel> createTeachingAssignment({
    required String teacherId,
    required String subjectId,
    required String classId,
  });
  Future<void> deleteTeachingAssignment(String id);

  Future<List<ProfileModel>> getAllProfiles();
  Future<ProfileModel> toggleUserStatus({
    required String userId,
    required bool isActive,
  });
  Future<ProfileModel> updateUserRole({
    required String userId,
    required UserRole newRole,
  });
  Future<ProfileModel> assignStudentToClass({
    required String studentId,
    required String? classId,
  });

  Future<int> getAbsenceThreshold();
  Future<void> updateAbsenceThreshold(int threshold);
  Future<List<ThresholdAlertModel>> getStudentsAboveThreshold();
  Future<List<Map<String, dynamic>>> getGlobalAbsenceStats();
  Future<List<AuditLogModel>> getAuditLogs({String? tableFilter, int limit = 100});

  Future<List<SessionModel>> getClassSessions(String classId);
  Future<List<AttendanceModel>> getSessionAttendances(String sessionId);
}

class SupabaseDirectorRemoteDataSource implements DirectorRemoteDataSource {
  final SupabaseClient client;

  const SupabaseDirectorRemoteDataSource({required this.client});

  @override
  Future<List<ClassModel>> getClasses() async {
    try {
      final data = await client
          .from('classes')
          .select()
          .order('name', ascending: true);
      return (data as List<dynamic>)
          .map((item) => ClassModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de récupérer les classes : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors de la récupération des classes.');
    }
  }

  @override
  Future<ClassModel> createClass(String name) async {
    try {
      final data = await client
          .from('classes')
          .insert({'name': name.trim()})
          .select()
          .single();
      return ClassModel.fromJson(data);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de créer la classe : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la création de la classe.');
    }
  }

  @override
  Future<void> deleteClass(String id) async {
    try {
      await client.from('classes').delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de supprimer la classe : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la suppression de la classe.');
    }
  }

  @override
  Future<List<SubjectModel>> getSubjects() async {
    try {
      final data = await client
          .from('subjects')
          .select()
          .order('name', ascending: true);
      return (data as List<dynamic>)
          .map((item) => SubjectModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de récupérer les matières : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors de la récupération des matières.');
    }
  }

  @override
  Future<SubjectModel> createSubject({required String name, String? code}) async {
    try {
      final payload = <String, dynamic>{'name': name.trim()};
      if (code != null && code.trim().isNotEmpty) {
        payload['code'] = code.trim();
      }
      final data = await client
          .from('subjects')
          .insert(payload)
          .select()
          .single();
      return SubjectModel.fromJson(data);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de créer la matière : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la création de la matière.');
    }
  }

  @override
  Future<void> deleteSubject(String id) async {
    try {
      await client.from('subjects').delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de supprimer la matière : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la suppression de la matière.');
    }
  }

  @override
  Future<List<TeachingAssignmentModel>> getTeachingAssignments() async {
    try {
      final data = await client.from('teaching_assignments').select('''
        id,
        teacher_id,
        subject_id,
        class_id,
        profiles:teacher_id (full_name),
        subjects:subject_id (name),
        classes:class_id (name)
      ''');
      return (data as List<dynamic>)
          .map((item) => TeachingAssignmentModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la récupération des affectations : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des affectations.');
    }
  }

  @override
  Future<TeachingAssignmentModel> createTeachingAssignment({
    required String teacherId,
    required String subjectId,
    required String classId,
  }) async {
    try {
      final inserted = await client.from('teaching_assignments').insert({
        'teacher_id': teacherId,
        'subject_id': subjectId,
        'class_id': classId,
      }).select('''
        id,
        teacher_id,
        subject_id,
        class_id,
        profiles:teacher_id (full_name),
        subjects:subject_id (name),
        classes:class_id (name)
      ''').single();

      return TeachingAssignmentModel.fromJson(inserted);
    } on PostgrestException catch (e) {
      throw ServerFailure('Cette affectation existe déjà ou est invalide : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la création de l\'affectation.');
    }
  }

  @override
  Future<void> deleteTeachingAssignment(String id) async {
    try {
      await client.from('teaching_assignments').delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la suppression de l\'affectation : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la suppression.');
    }
  }

  @override
  Future<List<ProfileModel>> getAllProfiles() async {
    try {
      final data = await client
          .from('profiles')
          .select()
          .order('full_name', ascending: true);
      return (data as List<dynamic>)
          .map((item) => ProfileModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de récupérer les comptes : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors de la récupération des utilisateurs.');
    }
  }

  @override
  Future<ProfileModel> toggleUserStatus({
    required String userId,
    required bool isActive,
  }) async {
    try {
      final data = await client
          .from('profiles')
          .update({'is_active': isActive})
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(data);
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la mise à jour du statut : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la modification du statut utilisateur.');
    }
  }

  @override
  Future<ProfileModel> updateUserRole({
    required String userId,
    required UserRole newRole,
  }) async {
    try {
      final data = await client
          .from('profiles')
          .update({'role': newRole.value})
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(data);
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la modification du rôle : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors du changement de rôle.');
    }
  }

  @override
  Future<ProfileModel> assignStudentToClass({
    required String studentId,
    required String? classId,
  }) async {
    try {
      final data = await client
          .from('profiles')
          .update({'class_id': classId})
          .eq('id', studentId)
          .select()
          .single();
      return ProfileModel.fromJson(data);
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de l\'affectation de l\'étudiant : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de l\'affectation à la classe.');
    }
  }

  @override
  Future<int> getAbsenceThreshold() async {
    try {
      final data = await client
          .from('settings')
          .select('absence_threshold')
          .eq('id', 1)
          .maybeSingle();
      if (data == null) return 3;
      return (data['absence_threshold'] as num?)?.toInt() ?? 3;
    } catch (_) {
      return 3;
    }
  }

  @override
  Future<void> updateAbsenceThreshold(int threshold) async {
    try {
      await client.from('settings').upsert({
        'id': 1,
        'absence_threshold': threshold,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de modifier le seuil : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la mise à jour du seuil.');
    }
  }

  @override
  Future<List<ThresholdAlertModel>> getStudentsAboveThreshold() async {
    try {
      final data = await client
          .from('students_above_absence_threshold')
          .select();
      return (data as List<dynamic>)
          .map((item) =>
              ThresholdAlertModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de récupérer les alertes : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la récupération des alertes.');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getGlobalAbsenceStats() async {
    try {
      final data = await client
          .from('student_subject_absence_stats')
          .select();
      return (data as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de récupérer les statistiques : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la récupération des statistiques.');
    }
  }

  @override
  Future<List<AuditLogModel>> getAuditLogs({String? tableFilter, int limit = 100}) async {
    try {
      var query = client.from('audit_logs').select();
      if (tableFilter != null && tableFilter.isNotEmpty) {
        query = query.eq('table_name', tableFilter);
      }
      final data = await query.order('created_at', ascending: false).limit(limit);
      return (data as List<dynamic>)
          .map((item) => AuditLogModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur chargement journal d\'audit : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement de l\'audit.');
    }
  }

  @override
  Future<List<SessionModel>> getClassSessions(String classId) async {
    try {
      final data = await client.from('sessions').select('''
        id,
        class_id,
        subject_id,
        teacher_id,
        starts_at,
        ends_at,
        status,
        classes:class_id (name),
        subjects:subject_id (name),
        profiles:teacher_id (full_name)
      ''').eq('class_id', classId).order('starts_at', ascending: false);

      return (data as List<dynamic>)
          .map((item) => SessionModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de charger les séances de la classe : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des séances.');
    }
  }

  @override
  Future<List<AttendanceModel>> getSessionAttendances(String sessionId) async {
    try {
      final data = await client.from('attendances').select('''
        id,
        session_id,
        student_id,
        status,
        check_in_time,
        latitude,
        longitude,
        validation_status,
        validated_by,
        validated_at,
        profiles:student_id (full_name, email)
      ''').eq('session_id', sessionId);

      return (data as List<dynamic>)
          .map((item) => AttendanceModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de charger la liste d\'appel : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des présences.');
    }
  }
}


