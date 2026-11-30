import 'package:projet_absence/data/datasources/remote/justification_remote_datasource.dart';
import 'package:projet_absence/domain/entities/app_notification_entity.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/repositories/justification_repository.dart';

class JustificationRepositoryImpl implements JustificationRepository {
  final JustificationRemoteDataSource remoteDataSource;

  const JustificationRepositoryImpl({required this.remoteDataSource});

  @override
  Future<List<JustificationEntity>> getStudentJustifications() =>
      remoteDataSource.getStudentJustifications();

  @override
  Future<List<JustificationEntity>> getTeacherPendingJustifications() =>
      remoteDataSource.getTeacherPendingJustifications();

  @override
  Future<JustificationEntity> submitJustification({
    required String attendanceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  }) =>
      remoteDataSource.submitJustification(
        attendanceId: attendanceId,
        reason: reason,
        fileBytes: fileBytes,
        fileName: fileName,
      );

  @override
  Future<JustificationEntity> reviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? sessionInfo,
    String? teacherComment,
  }) =>
      remoteDataSource.reviewJustification(
        justificationId: justificationId,
        accept: accept,
        studentId: studentId,
        sessionInfo: sessionInfo,
        teacherComment: teacherComment,
      );

  @override
  Future<JustificationEntity> escalateJustification({
    required String justificationId,
    required String studentId,
  }) =>
      remoteDataSource.escalateJustification(
        justificationId: justificationId,
        studentId: studentId,
      );

  @override
  Future<List<JustificationEntity>> getDirectorPendingJustifications() =>
      remoteDataSource.getDirectorPendingJustifications();

  @override
  Future<JustificationEntity> directorReviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? directorComment,
    String? sessionInfo,
  }) =>
      remoteDataSource.directorReviewJustification(
        justificationId: justificationId,
        accept: accept,
        studentId: studentId,
        directorComment: directorComment,
        sessionInfo: sessionInfo,
      );

  @override
  Future<List<AppNotificationEntity>> getMyNotifications() =>
      remoteDataSource.getMyNotifications();

  @override
  Future<void> markNotificationAsRead(String id) =>
      remoteDataSource.markNotificationAsRead(id);
}

