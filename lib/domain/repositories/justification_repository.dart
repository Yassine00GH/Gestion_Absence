import 'package:projet_absence/domain/entities/app_notification_entity.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';

/// Contract for managing justifications (submission, review) and notifications.
abstract class JustificationRepository {
  Future<List<JustificationEntity>> getStudentJustifications();
  Future<List<JustificationEntity>> getTeacherPendingJustifications();
  Future<JustificationEntity> submitJustification({
    required String attendanceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  });
  Future<JustificationEntity> reviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? sessionInfo,
    String? teacherComment,
  });
  Future<JustificationEntity> escalateJustification({
    required String justificationId,
    required String studentId,
  });
  Future<List<JustificationEntity>> getDirectorPendingJustifications();
  Future<JustificationEntity> directorReviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? directorComment,
    String? sessionInfo,
  });
  Future<List<AppNotificationEntity>> getMyNotifications();
  Future<void> markNotificationAsRead(String id);
}

