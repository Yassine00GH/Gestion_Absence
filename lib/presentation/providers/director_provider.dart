import 'package:flutter/foundation.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/audit_log_entity.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/director_repository.dart';

class DirectorProvider extends ChangeNotifier {
  final DirectorRepository directorRepository;

  List<ClassEntity> _classes = [];
  List<SubjectEntity> _subjects = [];
  List<TeachingAssignmentEntity> _assignments = [];
  List<Profile> _profiles = [];

  int _absenceThreshold = 3;
  List<ThresholdAlertEntity> _thresholdAlerts = [];
  List<Map<String, dynamic>> _globalStats = [];
  List<AuditLogEntity> _auditLogs = [];

  String _selectedPeriod = 'all'; // 'all', 'month', 'semester'
  String? _selectedClassFilter; // null = toutes les classes

  bool _isLoading = false;
  String? _errorMessage;

  DirectorProvider({required this.directorRepository});

  List<ClassEntity> get classes => List.unmodifiable(_classes);
  List<SubjectEntity> get subjects => List.unmodifiable(_subjects);
  List<TeachingAssignmentEntity> get assignments =>
      List.unmodifiable(_assignments);
  List<Profile> get profiles => List.unmodifiable(_profiles);

  int get absenceThreshold => _absenceThreshold;
  List<ThresholdAlertEntity> get thresholdAlerts =>
      List.unmodifiable(_thresholdAlerts);
  List<Map<String, dynamic>> get globalStats =>
      List.unmodifiable(_globalStats);
  List<AuditLogEntity> get auditLogs => List.unmodifiable(_auditLogs);

  String get selectedPeriod => _selectedPeriod;
  String? get selectedClassFilter => _selectedClassFilter;

  List<Map<String, dynamic>> get filteredGlobalStats {
    if (_selectedClassFilter == null || _selectedClassFilter!.isEmpty) {
      return List.unmodifiable(_globalStats);
    }
    final selectedClass =
        _classes.where((c) => c.id == _selectedClassFilter).firstOrNull;
    if (selectedClass == null || selectedClass.name.isEmpty) {
      return List.unmodifiable(_globalStats);
    }
    return List.unmodifiable(
      _globalStats.where((s) => s['class_name'] == selectedClass.name),
    );
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  @visibleForTesting
  void setProfilesForTesting(List<Profile> profiles) {
    _profiles = List.from(profiles);
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadAll() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        directorRepository.getClasses(),
        directorRepository.getSubjects(),
        directorRepository.getTeachingAssignments(),
        directorRepository.getAllProfiles(),
      ]);

      _classes = results[0] as List<ClassEntity>;
      _subjects = results[1] as List<SubjectEntity>;
      _assignments = results[2] as List<TeachingAssignmentEntity>;
      _profiles = results[3] as List<Profile>;

      // Also load statistics, alerts and audit trail
      await loadStatsAndAlerts();
      await loadAuditLogs();
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger les données du directeur.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadStatsAndAlerts() async {
    try {
      final results = await Future.wait([
        directorRepository.getAbsenceThreshold(),
        directorRepository.getStudentsAboveThreshold(),
        directorRepository.getGlobalAbsenceStats(),
      ]);
      _absenceThreshold = results[0] as int;
      _thresholdAlerts = results[1] as List<ThresholdAlertEntity>;
      _globalStats = results[2] as List<Map<String, dynamic>>;
      notifyListeners();
    } catch (_) {
      // Keep defaults
    }
  }

  Future<bool> setAbsenceThreshold(int newThreshold) async {
    _errorMessage = null;
    try {
      await directorRepository.updateAbsenceThreshold(newThreshold);
      _absenceThreshold = newThreshold;
      _thresholdAlerts =
          await directorRepository.getStudentsAboveThreshold();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de la mise à jour du seuil.';
      notifyListeners();
      return false;
    }
  }

  // --- Classes ---
  Future<bool> createClass(String name) async {
    _errorMessage = null;
    try {
      final newClass = await directorRepository.createClass(name);
      _classes = [..._classes, newClass];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteClass(String id) async {
    _errorMessage = null;
    try {
      await directorRepository.deleteClass(id);
      _classes = _classes.where((c) => c.id != id).toList();
      _assignments = _assignments.where((a) => a.classId != id).toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  // --- Subjects ---
  Future<bool> createSubject({required String name, String? code}) async {
    _errorMessage = null;
    try {
      final newSubject =
          await directorRepository.createSubject(name: name, code: code);
      _subjects = [..._subjects, newSubject];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteSubject(String id) async {
    _errorMessage = null;
    try {
      await directorRepository.deleteSubject(id);
      _subjects = _subjects.where((s) => s.id != id).toList();
      _assignments = _assignments.where((a) => a.subjectId != id).toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  // --- Teaching Assignments ---
  Future<bool> createTeachingAssignment({
    required String teacherId,
    required String subjectId,
    required String classId,
  }) async {
    _errorMessage = null;
    try {
      final assignment = await directorRepository.createTeachingAssignment(
        teacherId: teacherId,
        subjectId: subjectId,
        classId: classId,
      );
      _assignments = [..._assignments, assignment];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteTeachingAssignment(String id) async {
    _errorMessage = null;
    try {
      await directorRepository.deleteTeachingAssignment(id);
      _assignments = _assignments.where((a) => a.id != id).toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  // --- Profiles & Accounts ---
  Future<bool> toggleUserStatus({
    required String userId,
    required bool isActive,
  }) async {
    _errorMessage = null;
    try {
      final updated = await directorRepository.toggleUserStatus(
        userId: userId,
        isActive: isActive,
      );
      _profiles = [
        for (final p in _profiles)
          if (p.id == userId) updated else p
      ];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateUserRole({
    required String userId,
    required UserRole newRole,
  }) async {
    _errorMessage = null;
    try {
      final updated = await directorRepository.updateUserRole(
        userId: userId,
        newRole: newRole,
      );
      _profiles = [
        for (final p in _profiles)
          if (p.id == userId) updated else p
      ];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> assignStudentToClass({
    required String studentId,
    required String? classId,
  }) async {
    _errorMessage = null;
    try {
      final updated = await directorRepository.assignStudentToClass(
        studentId: studentId,
        classId: classId,
      );
      _profiles = [
        for (final p in _profiles)
          if (p.id == studentId) updated else p
      ];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> loadAuditLogs({String? tableFilter}) async {
    try {
      _auditLogs =
          await directorRepository.getAuditLogs(tableFilter: tableFilter);
      notifyListeners();
    } catch (_) {}
  }

  void setPeriod(String period) {
    if (_selectedPeriod != period) {
      _selectedPeriod = period;
      notifyListeners();
    }
  }

  void setClassFilter(String? classId) {
    if (_selectedClassFilter != classId) {
      _selectedClassFilter = classId;
      notifyListeners();
    }
  }

  Future<List<SessionEntity>> loadClassSessions(String classId) async {
    try {
      return await directorRepository.getClassSessions(classId);
    } catch (_) {
      return [];
    }
  }

  Future<List<AttendanceEntity>> loadSessionAttendances(String sessionId) async {
    try {
      return await directorRepository.getSessionAttendances(sessionId);
    } catch (_) {
      return [];
    }
  }
}

