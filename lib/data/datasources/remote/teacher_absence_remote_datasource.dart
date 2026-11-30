import 'dart:typed_data';

import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/data/models/teacher_absence_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

abstract class TeacherAbsenceRemoteDataSource {
  Future<int> applyExpiredPenalties();
  Future<List<TeacherAbsenceModel>> getAllTeacherAbsences();
  Future<List<TeacherAbsenceModel>> getMyTeacherAbsences();
  Future<TeacherAbsenceModel> recordTeacherAbsence({
    required String teacherId,
    required DateTime absenceDate,
    required double penaltyAmount,
    String? sessionId,
    String? directorComment,
  });
  Future<TeacherAbsenceModel> submitTeacherJustification({
    required String absenceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  });
  Future<TeacherAbsenceModel> reviewTeacherJustification({
    required String absenceId,
    required bool accept,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  });
  Future<TeacherAbsenceModel> applyFinancialPenalty({
    required String absenceId,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  });
  Future<void> deleteTeacherAbsence(String absenceId);
}

class SupabaseTeacherAbsenceRemoteDataSource
    implements TeacherAbsenceRemoteDataSource {
  final SupabaseClient client;
  static const _uuid = Uuid();

  static const _selectColumns = '''
    id,
    teacher_id,
    session_id,
    absence_date,
    deadline_at,
    status,
    justification_reason,
    justification_file_path,
    justified_at,
    director_comment,
    penalty_amount,
    penalty_applied,
    created_at,
    teacher:teacher_id (full_name, email),
    sessions:session_id (
      subjects:subject_id (name),
      classes:class_id (name)
    )
  ''';

  const SupabaseTeacherAbsenceRemoteDataSource({required this.client});

  @override
  Future<int> applyExpiredPenalties() async {
    try {
      final result =
          await client.rpc<dynamic>('apply_expired_teacher_absence_penalties');
      if (result is num) return result.toInt();
      return 0;
    } catch (_) {
      return 0;
    }
  }

  Future<List<TeacherAbsenceModel>> _mapRowsWithUrls(List<dynamic> data) async {
    final list = <TeacherAbsenceModel>[];
    for (final item in data) {
      final map = item as Map<String, dynamic>;
      String? fileUrl;
      final path = map['justification_file_path'] as String?;
      if (path != null && path.isNotEmpty) {
        try {
          fileUrl = await client.storage
              .from('justifications')
              .createSignedUrl(path, 3600);
        } catch (_) {}
      }
      list.add(TeacherAbsenceModel.fromJson(map, fileUrl: fileUrl));
    }
    return list;
  }

  @override
  Future<List<TeacherAbsenceModel>> getAllTeacherAbsences() async {
    try {
      await applyExpiredPenalties();
      final data = await client
          .from('teacher_absences')
          .select(_selectColumns)
          .order('absence_date', ascending: false);
      return _mapRowsWithUrls(data as List<dynamic>);
    } on PostgrestException catch (e) {
      throw ServerFailure(
        'Impossible de charger les absences enseignants : ${e.message}',
      );
    } catch (_) {
      throw const ServerFailure(
        'Erreur réseau lors du chargement des absences enseignants.',
      );
    }
  }

  @override
  Future<List<TeacherAbsenceModel>> getMyTeacherAbsences() async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      await applyExpiredPenalties();
      final data = await client
          .from('teacher_absences')
          .select(_selectColumns)
          .eq('teacher_id', user.id)
          .order('absence_date', ascending: false);
      return _mapRowsWithUrls(data as List<dynamic>);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure(
        'Impossible de charger vos absences : ${e.message}',
      );
    } catch (_) {
      throw const ServerFailure(
        'Erreur réseau lors du chargement de vos absences.',
      );
    }
  }

  @override
  Future<TeacherAbsenceModel> recordTeacherAbsence({
    required String teacherId,
    required DateTime absenceDate,
    required double penaltyAmount,
    String? sessionId,
    String? directorComment,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final deadline = absenceDate.add(const Duration(hours: 24));
      final payload = <String, dynamic>{
        'teacher_id': teacherId,
        'absence_date': absenceDate.toUtc().toIso8601String(),
        'deadline_at': deadline.toUtc().toIso8601String(),
        'status': 'unjustified',
        'penalty_amount': penaltyAmount,
        'penalty_applied': false,
        'recorded_by': user.id,
      };
      if (sessionId != null && sessionId.isNotEmpty) {
        payload['session_id'] = sessionId;
      }
      if (directorComment != null && directorComment.trim().isNotEmpty) {
        payload['director_comment'] = directorComment.trim();
      }

      final inserted = await client
          .from('teacher_absences')
          .insert(payload)
          .select(_selectColumns)
          .single();

      try {
        await client.from('notifications').insert({
          'user_id': teacherId,
          'title': 'Absence enregistrée — Délai 24h',
          'body':
              'Une absence a été signalée par la direction. Vous avez 24 heures pour déposer un justificatif, sinon une retenue financière de ${penaltyAmount.toStringAsFixed(0)} DT sera appliquée sur votre salaire.',
          'is_read': false,
        });
      } catch (_) {}

      return TeacherAbsenceModel.fromJson(inserted);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure(
        'Impossible d\'enregistrer l\'absence enseignant : ${e.message}',
      );
    } catch (_) {
      throw const ServerFailure(
        'Erreur lors de l\'enregistrement de l\'absence enseignant.',
      );
    }
  }

  @override
  Future<TeacherAbsenceModel> submitTeacherJustification({
    required String absenceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      String? uploadedPath;
      if (fileBytes != null && fileBytes.isNotEmpty && fileName != null) {
        final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
        final storagePath = '${user.id}/${_uuid.v4()}_$cleanName';
        await client.storage.from('justifications').uploadBinary(
              storagePath,
              Uint8List.fromList(fileBytes),
            );
        uploadedPath = storagePath;
      }

      final updatePayload = <String, dynamic>{
        'status': 'pending',
        'justification_reason': reason.trim(),
        'justified_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (uploadedPath != null) {
        updatePayload['justification_file_path'] = uploadedPath;
      }

      final updated = await client
          .from('teacher_absences')
          .update(updatePayload)
          .eq('id', absenceId)
          .select(_selectColumns)
          .single();

      try {
        final directors = await client
            .from('profiles')
            .select('id')
            .eq('role', 'director');
        for (final d in directors as List<dynamic>) {
          final dirId = (d as Map<String, dynamic>)['id'] as String;
          await client.from('notifications').insert({
            'user_id': dirId,
            'title': 'Justificatif d\'absence enseignant',
            'body':
                'Un enseignant a soumis un justificatif pour son absence dans le délai de 24h.',
            'is_read': false,
          });
        }
      } catch (_) {}

      String? signedUrl;
      if (uploadedPath != null) {
        try {
          signedUrl = await client.storage
              .from('justifications')
              .createSignedUrl(uploadedPath, 3600);
        } catch (_) {}
      }

      return TeacherAbsenceModel.fromJson(updated, fileUrl: signedUrl);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST116') {
        throw const ServerFailure(
          'Délai de 24h expiré : vous ne pouvez plus justifier cette absence.',
        );
      }
      throw ServerFailure(
        'Impossible d\'envoyer le justificatif : ${e.message}',
      );
    } catch (_) {
      throw const ServerFailure(
        'Erreur lors de l\'envoi du justificatif.',
      );
    }
  }

  @override
  Future<TeacherAbsenceModel> reviewTeacherJustification({
    required String absenceId,
    required bool accept,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final updatePayload = <String, dynamic>{
        'status': accept ? 'accepted' : 'rejected',
        'penalty_applied': !accept,
        'penalty_amount': penaltyAmount,
        'reviewed_by': user.id,
        'reviewed_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (directorComment != null && directorComment.trim().isNotEmpty) {
        updatePayload['director_comment'] = directorComment.trim();
      }

      final updated = await client
          .from('teacher_absences')
          .update(updatePayload)
          .eq('id', absenceId)
          .select(_selectColumns)
          .single();

      try {
        await client.from('notifications').insert({
          'user_id': teacherId,
          'title': accept
              ? 'Absence justifiée et validée'
              : 'Justificatif refusé — Sanction financière',
          'body': accept
              ? 'Votre justificatif d\'absence a été accepté par la direction. Aucune retenue sur salaire.'
              : 'Votre justificatif a été refusé. Une retenue financière de ${penaltyAmount.toStringAsFixed(0)} DT est appliquée sur votre salaire${directorComment != null && directorComment.trim().isNotEmpty ? ' (${directorComment.trim()})' : ''}.',
          'is_read': false,
        });
      } catch (_) {}

      return TeacherAbsenceModel.fromJson(updated);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la décision : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors du traitement du justificatif.');
    }
  }

  @override
  Future<TeacherAbsenceModel> applyFinancialPenalty({
    required String absenceId,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  }) async {
    try {
      final user = client.auth.currentUser;
      if (user == null) throw const AuthFailure('Session expirée.');

      final updated = await client
          .from('teacher_absences')
          .update({
            'status': 'penalized',
            'penalty_applied': true,
            'penalty_amount': penaltyAmount,
            'director_comment':
                (directorComment != null && directorComment.trim().isNotEmpty)
                    ? directorComment.trim()
                    : 'Absence non justifiée sous 24h : retenue financière appliquée sur salaire.',
            'reviewed_by': user.id,
            'reviewed_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', absenceId)
          .select(_selectColumns)
          .single();

      try {
        await client.from('notifications').insert({
          'user_id': teacherId,
          'title': 'Sanction financière sur salaire appliquée',
          'body':
              'Une retenue sur salaire de ${penaltyAmount.toStringAsFixed(0)} DT a été appliquée suite à une absence non justifiée dans le délai de 24h.',
          'is_read': false,
        });
      } catch (_) {}

      return TeacherAbsenceModel.fromJson(updated);
    } on Failure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ServerFailure('Erreur lors de la sanction : ${e.message}');
    } catch (_) {
      throw const ServerFailure(
          'Erreur lors de l\'application de la sanction financière.');
    }
  }

  @override
  Future<void> deleteTeacherAbsence(String absenceId) async {
    try {
      await client.from('teacher_absences').delete().eq('id', absenceId);
    } on PostgrestException catch (e) {
      throw ServerFailure(
          'Impossible de supprimer cette absence : ${e.message}');
    } catch (_) {
      throw const ServerFailure('Erreur lors de la suppression.');
    }
  }
}
