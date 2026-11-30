import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/core/services/local_attendance_service.dart';
import 'package:projet_absence/core/services/sync_service.dart';
import 'package:projet_absence/data/models/attendance_model.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/repositories/teacher_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TeacherProvider extends ChangeNotifier {
  final TeacherRepository teacherRepository;
  final SyncService? syncService;
  final LocalAttendanceService? localAttendanceService;

  List<TeachingAssignmentEntity> _assignments = [];
  List<SessionEntity> _sessions = [];
  List<Profile> _currentClassStudents = [];
  Map<String, AttendanceEntity> _attendances = {}; // studentId -> AttendanceEntity
  StreamSubscription<List<Map<String, dynamic>>>? _realtimeSubscription;
  int _unsyncedCount = 0;

  bool _isLoading = false;
  String? _errorMessage;

  TeacherProvider({
    required this.teacherRepository,
    this.syncService,
    this.localAttendanceService,
  });

  List<TeachingAssignmentEntity> get assignments =>
      List.unmodifiable(_assignments);
  List<SessionEntity> get sessions => List.unmodifiable(_sessions);
  List<Profile> get currentClassStudents =>
      List.unmodifiable(_currentClassStudents);
  Map<String, AttendanceEntity> get attendances =>
      Map.unmodifiable(_attendances);
  int get unsyncedCount => _unsyncedCount;

  Future<void> refreshUnsyncedCount(String sessionId) async {
    if (localAttendanceService != null) {
      _unsyncedCount =
          await localAttendanceService!.getUnsyncedCountForSession(sessionId);
      notifyListeners();
    }
  }

  Future<int> syncOfflineAttendances(String sessionId) async {
    if (syncService != null) {
      final count = await syncService!.syncNow();
      await refreshUnsyncedCount(sessionId);
      return count;
    }
    return 0;
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  @visibleForTesting
  void setSessionsForTesting(List<SessionEntity> sessions) {
    _sessions = List.from(sessions);
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadSessionsAndAssignments() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        teacherRepository.getMyAssignments(),
        teacherRepository.getMySessions(),
      ]);

      _assignments = results[0] as List<TeachingAssignmentEntity>;
      _sessions = results[1] as List<SessionEntity>;
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger vos données enseignant.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createSession({
    required String classId,
    required String subjectId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    if (!endsAt.isAfter(startsAt)) {
      _errorMessage =
          'L\'heure de fin doit être postérieure à l\'heure de début.';
      notifyListeners();
      return false;
    }

    final conflict = findConflictingSession(
      startsAt: startsAt,
      endsAt: endsAt,
    );
    if (conflict != null) {
      final startStr =
          '${conflict.startsAt.hour.toString().padLeft(2, '0')}:${conflict.startsAt.minute.toString().padLeft(2, '0')}';
      final endStr =
          '${conflict.endsAt.hour.toString().padLeft(2, '0')}:${conflict.endsAt.minute.toString().padLeft(2, '0')}';
      _errorMessage =
          'Conflit d\'horaire : vous avez déjà "${conflict.subjectName}" (${conflict.className}) de $startStr à $endStr. Deux séances ne peuvent pas être programmées en même temps.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final newSession = await teacherRepository.createSession(
        classId: classId,
        subjectId: subjectId,
        startsAt: startsAt,
        endsAt: endsAt,
      );
      _sessions = [newSession, ..._sessions];
      _isLoading = false;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Returns an existing session of the teacher that overlaps `[startsAt, endsAt]`,
  /// or `null` if the time slot is free. Adjacent sessions (end == next start) are allowed.
  SessionEntity? findConflictingSession({
    required DateTime startsAt,
    required DateTime endsAt,
  }) {
    for (final existing in _sessions) {
      if (startsAt.isBefore(existing.endsAt) &&
          endsAt.isAfter(existing.startsAt)) {
        return existing;
      }
    }
    return null;
  }

  Future<bool> setSessionStatus(String sessionId, String status) async {
    _errorMessage = null;
    try {
      final updated = await teacherRepository.updateSessionStatus(
        sessionId: sessionId,
        status: status,
      );
      _sessions = [
        for (final s in _sessions)
          if (s.id == sessionId) updated else s
      ];
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteSession(String sessionId) async {
    _errorMessage = null;
    try {
      await teacherRepository.deleteSession(sessionId);
      _sessions = _sessions.where((s) => s.id != sessionId).toList();
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Impossible de supprimer la séance.';
      notifyListeners();
      return false;
    }
  }

  Future<void> loadRollCall(String sessionId, String classId) async {
    _isLoading = true;
    _errorMessage = null;
    _attendances = {};
    notifyListeners();

    try {
      final results = await Future.wait([
        teacherRepository.getClassStudents(classId),
        teacherRepository.getSessionAttendances(sessionId),
      ]);

      _currentClassStudents = results[0] as List<Profile>;
      final attendanceList = results[1] as List<AttendanceEntity>;

      _attendances = {
        for (final att in attendanceList) att.studentId: att,
      };
      await refreshUnsyncedCount(sessionId);
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger la liste d\'appel.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> markAttendance({
    required String sessionId,
    required String studentId,
    required String status,
    double? lat,
    double? lng,
  }) async {
    _errorMessage = null;
    try {
      final record = await teacherRepository.markAttendance(
        sessionId: sessionId,
        studentId: studentId,
        status: status,
        lat: lat,
        lng: lng,
      );

      _attendances = Map.from(_attendances)..[studentId] = record;
      await refreshUnsyncedCount(sessionId);
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> validateAllDeclarations(String sessionId) async {
    _errorMessage = null;
    try {
      await teacherRepository.validateAllSessionAttendances(sessionId);
      final updated = <String, AttendanceEntity>{};
      final now = DateTime.now();
      for (final entry in _attendances.entries) {
        updated[entry.key] = entry.value.copyWith(
          validationStatus: 'validated',
          validatedAt: now,
        );
      }
      _attendances = updated;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'Erreur lors de la validation des déclarations.';
      notifyListeners();
      return false;
    }
  }

  void listenToLiveRollCall(String sessionId) {
    _realtimeSubscription?.cancel();
    try {
      _realtimeSubscription = Supabase.instance.client
          .from('attendances')
          .stream(primaryKey: ['id'])
          .eq('session_id', sessionId)
          .listen((rows) {
            final updated = Map<String, AttendanceEntity>.from(_attendances);
            for (final row in rows) {
              final studentId = row['student_id'] as String;
              final status = row['status'] as String;
              final current = updated[studentId];
              if (current != null) {
                updated[studentId] = current.copyWith(status: status);
              } else {
                updated[studentId] = AttendanceModel.fromJson(row);
              }
            }
            _attendances = updated;
            notifyListeners();
          });
    } catch (_) {
      // Ignored in unit/widget tests
    }
  }

  void stopLiveRollCall() {
    _realtimeSubscription?.cancel();
    _realtimeSubscription = null;
  }

  @override
  void dispose() {
    stopLiveRollCall();
    super.dispose();
  }
}

