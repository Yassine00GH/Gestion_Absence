import 'package:flutter/foundation.dart';
import 'package:projet_absence/core/errors/failures.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';
import 'package:projet_absence/domain/repositories/student_repository.dart';

class StudentProvider extends ChangeNotifier {
  final StudentRepository studentRepository;

  List<SessionEntity> _schedule = [];
  Map<String, AttendanceEntity> _myAttendances = {}; // sessionId -> AttendanceEntity
  List<StudentSubjectStatEntity> _subjectStats = [];

  bool _isLoading = false;
  String? _errorMessage;

  StudentProvider({required this.studentRepository});

  List<SessionEntity> get schedule => List.unmodifiable(_schedule);
  Map<String, AttendanceEntity> get myAttendances =>
      Map.unmodifiable(_myAttendances);
  List<StudentSubjectStatEntity> get subjectStats =>
      List.unmodifiable(_subjectStats);

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AttendanceEntity? getAttendance(String sessionId) => _myAttendances[sessionId];

  bool hasCheckedIn(String sessionId) =>
      _myAttendances[sessionId]?.status == 'present';

  int get totalAbsences {
    return _subjectStats.fold<int>(
      0,
      (sum, item) => sum + item.absentCount,
    );
  }

  double get overallAbsenceRate {
    final totalSessions = _subjectStats.fold<int>(
      0,
      (sum, item) => sum + item.totalSessions,
    );
    if (totalSessions == 0) return 0.0;
    return double.parse(
      ((totalAbsences / totalSessions) * 100.0).toStringAsFixed(1),
    );
  }

  @visibleForTesting
  void setScheduleForTesting(List<SessionEntity> schedule) {
    _schedule = List.from(schedule);
  }

  @visibleForTesting
  void setAttendancesForTesting(Map<String, AttendanceEntity> attendances) {
    _myAttendances = Map.from(attendances);
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<void> loadDashboard() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        studentRepository.getMySchedule(),
        studentRepository.getMyAttendances(),
        studentRepository.getMyAbsenceStats(),
      ]);

      _schedule = results[0] as List<SessionEntity>;
      final attendanceList = results[1] as List<AttendanceEntity>;
      _myAttendances = {
        for (final att in attendanceList) att.sessionId: att,
      };
      _subjectStats = results[2] as List<StudentSubjectStatEntity>;
    } on Failure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger vos données de cours.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> checkIn(
    String sessionId, {
    double? lat,
    double? lng,
  }) async {
    _errorMessage = null;
    try {
      final attendance = await studentRepository.checkIn(
        sessionId: sessionId,
        lat: lat,
        lng: lng,
      );

      _myAttendances = Map.from(_myAttendances)..[sessionId] = attendance;
      notifyListeners();
      return true;
    } on Failure catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }
}

