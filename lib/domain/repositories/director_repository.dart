import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/audit_log_entity.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';

/// Contract for Director administration operations.
abstract class DirectorRepository {
  // Classes
  Future<List<ClassEntity>> getClasses();
  Future<ClassEntity> createClass(String name);
  Future<void> deleteClass(String id);

  // Subjects
  Future<List<SubjectEntity>> getSubjects();
  Future<SubjectEntity> createSubject({required String name, String? code});
  Future<void> deleteSubject(String id);

  // Teaching Assignments
  Future<List<TeachingAssignmentEntity>> getTeachingAssignments();
  Future<TeachingAssignmentEntity> createTeachingAssignment({
    required String teacherId,
    required String subjectId,
    required String classId,
  });
  Future<void> deleteTeachingAssignment(String id);

  // Profiles & Student assignments
  Future<List<Profile>> getAllProfiles();
  Future<Profile> toggleUserStatus({
    required String userId,
    required bool isActive,
  });
  Future<Profile> updateUserRole({
    required String userId,
    required UserRole newRole,
  });
  Future<Profile> assignStudentToClass({
    required String studentId,
    required String? classId,
  });

  // Statistics & Alerts
  Future<int> getAbsenceThreshold();
  Future<void> updateAbsenceThreshold(int threshold);
  Future<List<ThresholdAlertEntity>> getStudentsAboveThreshold();
  Future<List<Map<String, dynamic>>> getGlobalAbsenceStats();

  // Audit Logs (Phase 2)
  Future<List<AuditLogEntity>> getAuditLogs({String? tableFilter, int limit = 100});

  // Class Schedule & Sessions (Phase 4)
  Future<List<SessionEntity>> getClassSessions(String classId);
  Future<List<AttendanceEntity>> getSessionAttendances(String sessionId);
}


