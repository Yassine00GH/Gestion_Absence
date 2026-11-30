import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/attendance_model.dart';
import 'package:projet_absence/data/models/profile_model.dart';
import 'package:projet_absence/data/models/session_model.dart';
import 'package:projet_absence/data/models/teaching_assignment_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class TeacherRemoteDataSource {
  Future<List<TeachingAssignmentModel>> getMyAssignments();
  Future<List<SessionModel>> getMySessions();
  Future<SessionModel> createSession({
    required String classId,
    required String subjectId,
    required DateTime startsAt,
    required DateTime endsAt,
  });
  Future<SessionModel> updateSessionStatus({
    required String sessionId,
    required String status,
  });
  Future<void> deleteSession(String sessionId);
  Future<List<ProfileModel>> getClassStudents(String classId);
  Future<List<AttendanceModel>> getSessionAttendances(String sessionId);
  Future<AttendanceModel> markAttendance({
    required String sessionId,
    required String studentId,
    required String status,
    double? lat,
    double? lng,
  });

  Future<void> validateAllSessionAttendances(String sessionId);
}

class SupabaseTeacherRemoteDataSource implements TeacherRemoteDataSource {
  final SupabaseClient client;

  const SupabaseTeacherRemoteDataSource({required this.client});

  @override
  Future<List<TeachingAssignmentModel>> getMyAssignments() async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      if (currentUserId == null) {
        throw const AuthFailure('Session expirée.');
      }

      final data = await client.from('teaching_assignments').select('''
        id,
        teacher_id,
        subject_id,
        class_id,
        profiles:teacher_id (full_name),
        subjects:subject_id (name),
        classes:class_id (name)
      ''').eq('teacher_id', currentUserId);

      return (data as List<dynamic>)
          .map((item) =>
              TeachingAssignmentModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de charger vos affectations : ${e.message}');
    } catch (_) {
      throw const ServerFailure(
          'Erreur réseau lors du chargement des affectations.');
    }
  }

  @override
  Future<List<SessionModel>> getMySessions() async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      if (currentUserId == null) {
        throw const AuthFailure('Session expirée.');
      }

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
      ''').eq('teacher_id', currentUserId).order('starts_at', ascending: false);

      return (data as List<dynamic>)
          .map((item) => SessionModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de charger vos séances : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des séances.');
    }
  }

  @override
  Future<SessionModel> createSession({
    required String classId,
    required String subjectId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      if (currentUserId == null) {
        throw const AuthFailure('Session expirée.');
      }

      if (!endsAt.isAfter(startsAt)) {
        throw const ServerFailure(
          'L\'heure de fin doit être postérieure à l\'heure de début.',
        );
      }

      final startsUtc = startsAt.toUtc().toIso8601String();
      final endsUtc = endsAt.toUtc().toIso8601String();

      // Vérifie qu'aucune autre séance ne se chevauche pour cet enseignant ou cette classe
      final overlapping = await client
          .from('sessions')
          .select('id, teacher_id, class_id')
          .or('teacher_id.eq.$currentUserId,class_id.eq.$classId')
          .lt('starts_at', endsUtc)
          .gt('ends_at', startsUtc)
          .limit(1);

      if (overlapping.isNotEmpty) {
        final conflict = overlapping.first;
        final isSameTeacher = conflict['teacher_id'] == currentUserId;
        throw ServerFailure(
          isSameTeacher
              ? 'Conflit d\'horaire : vous avez déjà une séance prévue sur ce créneau. Deux séances ne peuvent pas être programmées en même temps.'
              : 'Conflit d\'horaire : cette classe a déjà une séance programmée sur ce créneau avec un autre enseignant.',
        );
      }

      final inserted = await client.from('sessions').insert({
        'class_id': classId,
        'subject_id': subjectId,
        'teacher_id': currentUserId,
        'starts_at': startsUtc,
        'ends_at': endsUtc,
        'status': 'planned',
      }).select('''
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
      ''').single();

      return SessionModel.fromJson(inserted);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de créer la séance : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la création de la séance.');
    }
  }

  @override
  Future<SessionModel> updateSessionStatus({
    required String sessionId,
    required String status,
  }) async {
    try {
      final updated = await client
          .from('sessions')
          .update({'status': status})
          .eq('id', sessionId)
          .select('''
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
          ''')
          .single();

      return SessionModel.fromJson(updated);
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de mettre à jour le statut de la séance : ${e.message}');
    } catch (_) {
      throw const ServerFailure(
          'Erreur lors du changement de statut de la séance.');
    }
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    try {
      await client.from('sessions').delete().eq('id', sessionId);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de supprimer la séance : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la suppression de la séance.');
    }
  }

  @override
  Future<List<ProfileModel>> getClassStudents(String classId) async {
    try {
      final data = await client
          .from('profiles')
          .select()
          .eq('class_id', classId)
          .eq('role', 'student')
          .order('full_name', ascending: true);

      return (data as List<dynamic>)
          .map((item) => ProfileModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de récupérer les étudiants de la classe : ${e.message}');
    } catch (_) {
      throw const ServerFailure(
          'Erreur lors de la récupération des étudiants.');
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
        lat,
        lng,
        marked_by,
        created_at,
        validation_status,
        validated_by,
        validated_at,
        profiles:student_id (full_name)
      ''').eq('session_id', sessionId);

      return (data as List<dynamic>)
          .map((item) => AttendanceModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de charger les présences : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors du chargement de l\'appel.');
    }
  }

  @override
  Future<AttendanceModel> markAttendance({
    required String sessionId,
    required String studentId,
    required String status,
    double? lat,
    double? lng,
  }) async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      final payload = <String, dynamic>{
        'session_id': sessionId,
        'student_id': studentId,
        'status': status,
        'marked_by': currentUserId,
        'validation_status': 'validated',
        'validated_by': currentUserId,
        'validated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (lat != null) payload['lat'] = lat;
      if (lng != null) payload['lng'] = lng;

      final data = await client.from('attendances').upsert(
        payload,
        onConflict: 'session_id,student_id',
      ).select('''
        id,
        session_id,
        student_id,
        status,
        lat,
        lng,
        marked_by,
        created_at,
        validation_status,
        validated_by,
        validated_at,
        profiles:student_id (full_name)
      ''').single();

      return AttendanceModel.fromJson(data);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible d\'enregistrer la présence : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de l\'enregistrement de la présence.');
    }
  }

  @override
  Future<void> validateAllSessionAttendances(String sessionId) async {
    try {
      final currentUserId = client.auth.currentUser?.id;
      await client.from('attendances').update({
        'validation_status': 'validated',
        'validated_by': currentUserId,
        'validated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('session_id', sessionId);
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de valider les présences : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la validation collective.');
    }
  }
}

