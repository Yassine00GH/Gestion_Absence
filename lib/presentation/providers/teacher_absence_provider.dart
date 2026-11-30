import 'package:flutter/foundation.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/repositories/teacher_absence_repository.dart';

class TeacherAbsenceProvider extends ChangeNotifier {
  final TeacherAbsenceRepository repository;

  List<TeacherAbsenceEntity> _allAbsences = [];
  List<TeacherAbsenceEntity> _myAbsences = [];
  bool _isLoading = false;
  String? _errorMessage;

  TeacherAbsenceProvider({required this.repository});

  List<TeacherAbsenceEntity> get allAbsences => List.unmodifiable(_allAbsences);
  List<TeacherAbsenceEntity> get myAbsences => List.unmodifiable(_myAbsences);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Count of items requiring director attention (pending review or expired unpaid).
  int get directorActionCount =>
      _allAbsences.where((a) => a.isPending || a.isUnjustified).length;

  /// Count of teacher absences still needing justification within 24h.
  int get teacherPendingToJustifyCount =>
      _myAbsences.where((a) => a.canTeacherJustify).length;

  /// Total salary deduction amount applied across all teachers (director view).
  double get totalAppliedPenalties => _allAbsences
      .where((a) => a.isPenalized)
      .fold<double>(0.0, (sum, item) => sum + item.penaltyAmount);

  /// Total salary deduction amount applied to the logged-in teacher.
  double get myTotalPenalties => _myAbsences
      .where((a) => a.isPenalized)
      .fold<double>(0.0, (sum, item) => sum + item.penaltyAmount);

  Future<void> loadAllTeacherAbsences() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _allAbsences = await repository.getAllTeacherAbsences();
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger les absences enseignants.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMyTeacherAbsences() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _myAbsences = await repository.getMyTeacherAbsences();
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger vos absences.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> recordTeacherAbsence({
    required String teacherId,
    required DateTime absenceDate,
    required double penaltyAmount,
    String? sessionId,
    String? directorComment,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await repository.recordTeacherAbsence(
        teacherId: teacherId,
        absenceDate: absenceDate,
        penaltyAmount: penaltyAmount,
        sessionId: sessionId,
        directorComment: directorComment,
      );
      _allAbsences = [created, ..._allAbsences];
      _isLoading = false;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Impossible d\'enregistrer l\'absence.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> submitTeacherJustification({
    required String absenceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await repository.submitTeacherJustification(
        absenceId: absenceId,
        reason: reason,
        fileBytes: fileBytes,
        fileName: fileName,
      );
      _myAbsences = [
        for (final a in _myAbsences)
          if (a.id == absenceId) updated else a,
      ];
      _isLoading = false;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Impossible de soumettre le justificatif.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> reviewTeacherJustification({
    required String absenceId,
    required bool accept,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  }) async {
    _errorMessage = null;
    try {
      final updated = await repository.reviewTeacherJustification(
        absenceId: absenceId,
        accept: accept,
        teacherId: teacherId,
        penaltyAmount: penaltyAmount,
        directorComment: directorComment,
      );
      _allAbsences = [
        for (final a in _allAbsences)
          if (a.id == absenceId) updated else a,
      ];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors du traitement du justificatif.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> applyFinancialPenalty({
    required String absenceId,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  }) async {
    _errorMessage = null;
    try {
      final updated = await repository.applyFinancialPenalty(
        absenceId: absenceId,
        teacherId: teacherId,
        penaltyAmount: penaltyAmount,
        directorComment: directorComment,
      );
      _allAbsences = [
        for (final a in _allAbsences)
          if (a.id == absenceId) updated else a,
      ];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de l\'application de la sanction.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTeacherAbsence(String absenceId) async {
    _errorMessage = null;
    try {
      await repository.deleteTeacherAbsence(absenceId);
      _allAbsences = _allAbsences.where((a) => a.id != absenceId).toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Impossible de supprimer l\'absence.';
      notifyListeners();
      return false;
    }
  }
}
