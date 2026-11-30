import 'dart:typed_data';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/app_notification_model.dart';
import 'package:projet_absence/data/models/justification_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

abstract class JustificationRemoteDataSource {
  Future<List<JustificationModel>> getStudentJustifications();
  Future<List<JustificationModel>> getTeacherPendingJustifications();
  Future<JustificationModel> submitJustification({
    required String attendanceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  });
  Future<JustificationModel> reviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? sessionInfo,
    String? teacherComment,
  });
  Future<JustificationModel> escalateJustification({
    required String justificationId,
    required String studentId,
  });
  Future<List<JustificationModel>> getDirectorPendingJustifications();
  Future<JustificationModel> directorReviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? directorComment,
    String? sessionInfo,
  });
  Future<List<AppNotificationModel>> getMyNotifications();
  Future<void> markNotificationAsRead(String id);
}

class SupabaseJustificationRemoteDataSource
    implements JustificationRemoteDataSource {
  final SupabaseClient client;
  static const _uuid = Uuid();

  const SupabaseJustificationRemoteDataSource({required this.client});

  @override
  Future<List<JustificationModel>> getStudentJustifications() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final data = await client.from('justifications').select('''
        id,
        attendance_id,
        student_id,
        reason,
        file_path,
        status,
        reviewed_by,
        teacher_comment,
        director_comment,
        escalated_at,
        director_reviewed_by,
        director_reviewed_at,
        created_at,
        attendances:attendance_id (
          sessions:session_id (
            starts_at,
            subjects:subject_id (name)
          )
        )
      ''').eq('student_id', user.id).order('created_at', ascending: false);

      final list = <JustificationModel>[];
      for (final item in data as List<dynamic>) {
        final map = item as Map<String, dynamic>;
        String? fileUrl;
        final path = map['file_path'] as String?;
        if (path != null && path.isNotEmpty) {
          try {
            fileUrl = await client.storage
                .from('justifications')
                .createSignedUrl(path, 3600);
          } catch (_) {}
        }
        list.add(JustificationModel.fromJson(map, fileUrl: fileUrl));
      }
      return list;
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur chargement justificatifs : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des justificatifs.');
    }
  }

  @override
  Future<List<JustificationModel>> getTeacherPendingJustifications() async {
    try {
      final data = await client.from('justifications').select('''
        id,
        attendance_id,
        student_id,
        reason,
        file_path,
        status,
        reviewed_by,
        teacher_comment,
        director_comment,
        escalated_at,
        director_reviewed_by,
        director_reviewed_at,
        created_at,
        profiles:student_id (full_name),
        attendances:attendance_id (
          sessions:session_id (
            starts_at,
            subjects:subject_id (name)
          )
        )
      ''').eq('status', 'pending').order('created_at', ascending: false);

      final list = <JustificationModel>[];
      for (final item in data as List<dynamic>) {
        final map = item as Map<String, dynamic>;
        String? fileUrl;
        final path = map['file_path'] as String?;
        if (path != null && path.isNotEmpty) {
          try {
            fileUrl = await client.storage
                .from('justifications')
                .createSignedUrl(path, 3600);
          } catch (_) {}
        }
        list.add(JustificationModel.fromJson(map, fileUrl: fileUrl));
      }
      return list;
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de récupérer les justificatifs en attente : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors de la récupération.');
    }
  }

  @override
  Future<JustificationModel> submitJustification({
    required String attendanceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      String? uploadedFilePath;
      if (fileBytes != null && fileBytes.isNotEmpty && fileName != null) {
        final cleanFileName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
        final storagePath = '${user.id}/${_uuid.v4()}_$cleanFileName';

        await client.storage.from('justifications').uploadBinary(
              storagePath,
              Uint8List.fromList(fileBytes),
            );
        uploadedFilePath = storagePath;
      }

      final inserted = await client.from('justifications').insert({
        'attendance_id': attendanceId,
        'student_id': user.id,
        'reason': reason.trim(),
        'file_path': uploadedFilePath,
        'status': 'pending',
      }).select('''
        id,
        attendance_id,
        student_id,
        reason,
        file_path,
        status,
        reviewed_by,
        created_at
      ''').single();

      String? signedUrl;
      if (uploadedFilePath != null) {
        try {
          signedUrl = await client.storage
              .from('justifications')
              .createSignedUrl(uploadedFilePath, 3600);
        } catch (_) {}
      }

      return JustificationModel.fromJson(inserted, fileUrl: signedUrl);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.message.contains('duplicate key') || e.code == '23505') {
        throw const ServerFailure('Un justificatif existe déjà pour cette absence.');
      }
      throw ServerFailure('Impossible d\'envoyer le justificatif : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de l\'envoi du justificatif.');
    }
  }

  @override
  Future<JustificationModel> reviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? sessionInfo,
    String? teacherComment,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final newStatus = accept ? 'accepted' : 'rejected';

      final updateData = <String, dynamic>{
        'status': newStatus,
        'reviewed_by': user.id,
      };
      if (teacherComment != null && teacherComment.trim().isNotEmpty) {
        updateData['teacher_comment'] = teacherComment.trim();
      }

      final updated = await client
          .from('justifications')
          .update(updateData)
          .eq('id', justificationId)
          .select('''
            id,
            attendance_id,
            student_id,
            reason,
            file_path,
            status,
            reviewed_by,
            teacher_comment,
            director_comment,
            escalated_at,
            director_reviewed_by,
            director_reviewed_at,
            created_at
          ''')
          .single();

      // Notify the student
      final title = accept ? 'Justificatif accepté' : 'Justificatif refusé';
      final body = accept
          ? 'Votre justificatif pour ${sessionInfo ?? 'votre absence'} a été accepté par l\'enseignant.'
          : 'Votre justificatif pour ${sessionInfo ?? 'votre absence'} a été refusé par l\'enseignant${teacherComment != null && teacherComment.trim().isNotEmpty ? ' : ${teacherComment.trim()}' : ''}. Vous pouvez contester ce refus.';

      try {
        await client.from('notifications').insert({
          'user_id': studentId,
          'title': title,
          'body': body,
          'is_read': false,
        });
      } catch (_) {
        // Notification insertion failure does not block the review action
      }

      return JustificationModel.fromJson(updated);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la validation : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors du traitement du justificatif.');
    }
  }

  @override
  Future<JustificationModel> escalateJustification({
    required String justificationId,
    required String studentId,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final updated = await client
          .from('justifications')
          .update({
            'status': 'escalated',
            'escalated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', justificationId)
          .select('''
            id,
            attendance_id,
            student_id,
            reason,
            file_path,
            status,
            reviewed_by,
            teacher_comment,
            director_comment,
            escalated_at,
            director_reviewed_by,
            director_reviewed_at,
            created_at
          ''')
          .single();

      // Notify directors
      try {
        final directors = await client
            .from('profiles')
            .select('id')
            .eq('role', 'director');
        for (final d in directors as List<dynamic>) {
          final dirId = (d as Map<String, dynamic>)['id'] as String;
          await client.from('notifications').insert({
            'user_id': dirId,
            'title': 'Nouvelle réclamation escaladée',
            'body': 'Un étudiant conteste le refus de son justificatif et demande votre arbitrage.',
            'is_read': false,
          });
        }
      } catch (_) {}

      return JustificationModel.fromJson(updated);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de l\'escalade : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de l\'escalade de la réclamation.');
    }
  }

  @override
  Future<List<JustificationModel>> getDirectorPendingJustifications() async {
    try {
      final data = await client.from('justifications').select('''
        id,
        attendance_id,
        student_id,
        reason,
        file_path,
        status,
        reviewed_by,
        teacher_comment,
        director_comment,
        escalated_at,
        director_reviewed_by,
        director_reviewed_at,
        created_at,
        profiles:student_id (full_name),
        attendances:attendance_id (
          sessions:session_id (
            starts_at,
            subjects:subject_id (name)
          )
        )
      ''').eq('status', 'escalated').order('escalated_at', ascending: false);

      final list = <JustificationModel>[];
      for (final item in data as List<dynamic>) {
        final map = item as Map<String, dynamic>;
        String? fileUrl;
        final path = map['file_path'] as String?;
        if (path != null && path.isNotEmpty) {
          try {
            fileUrl = await client.storage
                .from('justifications')
                .createSignedUrl(path, 3600);
          } catch (_) {}
        }
        list.add(JustificationModel.fromJson(map, fileUrl: fileUrl));
      }
      return list;
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de récupérer les réclamations : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors de la récupération des réclamations.');
    }
  }

  @override
  Future<JustificationModel> directorReviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? directorComment,
    String? sessionInfo,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final newStatus = accept ? 'director_accepted' : 'director_rejected';

      final updateData = <String, dynamic>{
        'status': newStatus,
        'director_reviewed_by': user.id,
        'director_reviewed_at': DateTime.now().toIso8601String(),
      };
      if (directorComment != null && directorComment.trim().isNotEmpty) {
        updateData['director_comment'] = directorComment.trim();
      }

      final updated = await client
          .from('justifications')
          .update(updateData)
          .eq('id', justificationId)
          .select('''
            id,
            attendance_id,
            student_id,
            reason,
            file_path,
            status,
            reviewed_by,
            teacher_comment,
            director_comment,
            escalated_at,
            director_reviewed_by,
            director_reviewed_at,
            created_at
          ''')
          .single();

      // Notify the student
      final title = accept
          ? 'Réclamation acceptée par la direction'
          : 'Réclamation rejetée par la direction';
      final body = accept
          ? 'Votre réclamation pour ${sessionInfo ?? 'votre absence'} a été acceptée par la direction.'
          : 'Votre réclamation pour ${sessionInfo ?? 'votre absence'} a été rejetée définitivement par la direction${directorComment != null && directorComment.trim().isNotEmpty ? ' : ${directorComment.trim()}' : ''}.';

      try {
        await client.from('notifications').insert({
          'user_id': studentId,
          'title': title,
          'body': body,
          'is_read': false,
        });
      } catch (_) {}

      return JustificationModel.fromJson(updated);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur arbitrage direction : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de l\'arbitrage.');
    }
  }

  @override
  Future<List<AppNotificationModel>> getMyNotifications() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final data = await client
          .from('notifications')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      return (data as List<dynamic>)
          .map((item) =>
              AppNotificationModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Impossible de charger les notifications : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau lors du chargement des notifications.');
    }
  }

  @override
  Future<void> markNotificationAsRead(String id) async {
    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id);
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur mise à jour notification : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur réseau.');
    }
  }
}

