import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/attendance_model.dart';
import 'package:projet_absence/data/models/session_model.dart';
import 'package:projet_absence/data/models/student_subject_stat_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class StudentRemoteDataSource {
  Future<List<SessionModel>> getMySchedule();
  Future<List<AttendanceModel>> getMyAttendances();
  Future<List<StudentSubjectStatModel>> getMyAbsenceStats();
  Future<AttendanceModel> checkIn({
    required String sessionId,
    double? lat,
    double? lng,
  });
  Stream<List<AttendanceModel>> streamSessionAttendances(String sessionId);
}

class SupabaseStudentRemoteDataSource implements StudentRemoteDataSource {
  final SupabaseClient client;

  const SupabaseStudentRemoteDataSource({required this.client});

  @override
  Future<List<SessionModel>> getMySchedule() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Session expirée.');
      }

      // 1. Get student class_id
      final profileData = await client
          .from('profiles')
          .select('class_id')
          .eq('id', user.id)
          .maybeSingle();

      final classId = profileData?['class_id'] as String?;
      if (classId == null) {
        return [];
      }

      // 2. Fetch sessions for the student's class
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
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de charger l\'emploi du temps : ${e.message}');
    } catch (_) {
      throw const ServerFailure(
          'Erreur réseau lors du chargement de l\'emploi du temps.');
    }
  }

  @override
  Future<List<AttendanceModel>> getMyAttendances() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Session expirée.');
      }

      final data = await client
          .from('attendances')
          .select('''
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
          ''')
          .eq('student_id', user.id);

      return (data as List<dynamic>)
          .map((item) => AttendanceModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de récupérer vos présences : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des présences.');
    }
  }

  @override
  Future<List<StudentSubjectStatModel>> getMyAbsenceStats() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Session expirée.');
      }

      final data = await client
          .from('student_subject_absence_stats')
          .select()
          .eq('student_id', user.id);

      return (data as List<dynamic>)
          .map((item) =>
              StudentSubjectStatModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de calculer les statistiques : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors du calcul des statistiques.');
    }
  }

  @override
  Future<AttendanceModel> checkIn({
    required String sessionId,
    double? lat,
    double? lng,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Session expirée.');
      }

      final payload = <String, dynamic>{
        'session_id': sessionId,
        'student_id': user.id,
        'status': 'present',
        'marked_by': user.id,
        'validation_status': 'auto_declared',
      };
      if (lat != null) payload['lat'] = lat;
      if (lng != null) payload['lng'] = lng;

      final data = await client.from('attendances').insert(payload).select('''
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
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.message.contains('duplicate key') || e.code == '23505') {
        throw const ServerFailure('Vous avez déjà pointé pour cette séance.');
      }
      throw ServerFailure('Pointage impossible : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors de l\'enregistrement de votre présence.');
    }
  }

  @override
  Stream<List<AttendanceModel>> streamSessionAttendances(String sessionId) {
    return client
        .from('attendances')
        .stream(primaryKey: ['id'])
        .eq('session_id', sessionId)
        .map(
          (rows) => rows
              .map((row) => AttendanceModel.fromJson(row))
              .toList(),
        );
  }
}

