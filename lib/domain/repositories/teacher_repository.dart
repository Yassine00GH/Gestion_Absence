import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';

/// Contract for Teacher operations (sessions, assignments, roll calls).
abstract class TeacherRepository {
  Future<List<TeachingAssignmentEntity>> getMyAssignments();
  Future<List<SessionEntity>> getMySessions();
  Future<SessionEntity> createSession({
    required String classId,
    required String subjectId,
    required DateTime startsAt,
    required DateTime endsAt,
  });
  Future<SessionEntity> updateSessionStatus({
    required String sessionId,
    required String status,
  });
  Future<void> deleteSession(String sessionId);
  Future<List<Profile>> getClassStudents(String classId);
  Future<List<AttendanceEntity>> getSessionAttendances(String sessionId);
  Future<AttendanceEntity> markAttendance({
    required String sessionId,
    required String studentId,
    required String status,
    double? lat,
    double? lng,
  });
  Future<void> validateAllSessionAttendances(String sessionId);
}

