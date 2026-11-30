import 'package:flutter/foundation.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/domain/entities/app_notification_entity.dart';
import 'package:projet_absence/domain/entities/justification_entity.dart';
import 'package:projet_absence/domain/repositories/justification_repository.dart';

class JustificationProvider extends ChangeNotifier {
  final JustificationRepository justificationRepository;

  List<JustificationEntity> _studentJustifications = [];
  List<JustificationEntity> _pendingJustifications = [];
  List<JustificationEntity> _directorEscalatedJustifications = [];
  List<AppNotificationEntity> _notifications = [];

  bool _isLoading = false;
  String? _errorMessage;

  JustificationProvider({required this.justificationRepository});

  List<JustificationEntity> get studentJustifications =>
      List.unmodifiable(_studentJustifications);
  List<JustificationEntity> get pendingJustifications =>
      List.unmodifiable(_pendingJustifications);
  List<JustificationEntity> get directorEscalatedJustifications =>
      List.unmodifiable(_directorEscalatedJustifications);
  List<AppNotificationEntity> get notifications =>
      List.unmodifiable(_notifications);

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  int get pendingJustificationsCount => _pendingJustifications.length;
  int get directorEscalatedCount => _directorEscalatedJustifications.length;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  @visibleForTesting
  void setPendingJustificationsForTesting(List<JustificationEntity> list) {
    _pendingJustifications = List.from(list);
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadStudentJustifications() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _studentJustifications =
          await justificationRepository.getStudentJustifications();
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger vos justificatifs.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadTeacherPendingJustifications() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _pendingJustifications =
          await justificationRepository.getTeacherPendingJustifications();
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger les justificatifs à valider.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> submitJustification({
    required String attendanceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await justificationRepository.submitJustification(
        attendanceId: attendanceId,
        reason: reason,
        fileBytes: fileBytes,
        fileName: fileName,
      );

      _studentJustifications = [created, ..._studentJustifications];
      _isLoading = false;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de l\'envoi du justificatif.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> reviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? sessionInfo,
    String? teacherComment,
  }) async {
    _errorMessage = null;
    try {
      await justificationRepository.reviewJustification(
        justificationId: justificationId,
        accept: accept,
        studentId: studentId,
        sessionInfo: sessionInfo,
        teacherComment: teacherComment,
      );

      _pendingJustifications =
          _pendingJustifications.where((j) => j.id != justificationId).toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de la mise à jour du justificatif.';
      notifyListeners();
      return false;
    }
  }

  Future<void> loadDirectorEscalatedJustifications() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _directorEscalatedJustifications =
          await justificationRepository.getDirectorPendingJustifications();
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger les réclamations escaladées.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> escalateJustification(String justificationId) async {
    _errorMessage = null;
    try {
      final index =
          _studentJustifications.indexWhere((j) => j.id == justificationId);
      final studentId =
          index != -1 ? _studentJustifications[index].studentId : '';

      final updated = await justificationRepository.escalateJustification(
        justificationId: justificationId,
        studentId: studentId,
      );

      if (index != -1) {
        _studentJustifications[index] = updated;
      }
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de l\'escalade de la réclamation.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> directorReviewJustification({
    required String justificationId,
    required bool accept,
    required String studentId,
    String? directorComment,
    String? sessionInfo,
  }) async {
    _errorMessage = null;
    try {
      await justificationRepository.directorReviewJustification(
        justificationId: justificationId,
        accept: accept,
        studentId: studentId,
        directorComment: directorComment,
        sessionInfo: sessionInfo,
      );

      _directorEscalatedJustifications = _directorEscalatedJustifications
          .where((j) => j.id != justificationId)
          .toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de l\'arbitrage de la réclamation.';
      notifyListeners();
      return false;
    }
  }

  Future<void> loadNotifications() async {
    try {
      _notifications = await justificationRepository.getMyNotifications();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markNotificationAsRead(String id) async {
    try {
      await justificationRepository.markNotificationAsRead(id);
      _notifications = [
        for (final n in _notifications)
          if (n.id == id) n.copyWith(isRead: true) else n
      ];
      notifyListeners();
    } catch (_) {}
  }
}

