import 'package:projet_absence/data/datasources/remote/director_remote_datasource.dart';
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

class DirectorRepositoryImpl implements DirectorRepository {
  final DirectorRemoteDataSource remoteDataSource;

  const DirectorRepositoryImpl({required this.remoteDataSource});

  @override
  Future<List<ClassEntity>> getClasses() => remoteDataSource.getClasses();

  @override
  Future<ClassEntity> createClass(String name) =>
      remoteDataSource.createClass(name);

  @override
  Future<void> deleteClass(String id) => remoteDataSource.deleteClass(id);

  @override
  Future<List<SubjectEntity>> getSubjects() => remoteDataSource.getSubjects();

  @override
  Future<SubjectEntity> createSubject({required String name, String? code}) =>
      remoteDataSource.createSubject(name: name, code: code);

  @override
  Future<void> deleteSubject(String id) => remoteDataSource.deleteSubject(id);

  @override
  Future<List<TeachingAssignmentEntity>> getTeachingAssignments() =>
      remoteDataSource.getTeachingAssignments();

  @override
  Future<TeachingAssignmentEntity> createTeachingAssignment({
    required String teacherId,
    required String subjectId,
    required String classId,
  }) =>
      remoteDataSource.createTeachingAssignment(
        teacherId: teacherId,
        subjectId: subjectId,
        classId: classId,
      );

  @override
  Future<void> deleteTeachingAssignment(String id) =>
      remoteDataSource.deleteTeachingAssignment(id);

  @override
  Future<List<Profile>> getAllProfiles() => remoteDataSource.getAllProfiles();

  @override
  Future<Profile> toggleUserStatus({
    required String userId,
    required bool isActive,
  }) =>
      remoteDataSource.toggleUserStatus(userId: userId, isActive: isActive);

  @override
  Future<Profile> updateUserRole({
    required String userId,
    required UserRole newRole,
  }) =>
      remoteDataSource.updateUserRole(userId: userId, newRole: newRole);

  @override
  Future<Profile> assignStudentToClass({
    required String studentId,
    required String? classId,
  }) =>
      remoteDataSource.assignStudentToClass(
        studentId: studentId,
        classId: classId,
      );

  @override
  Future<int> getAbsenceThreshold() => remoteDataSource.getAbsenceThreshold();

  @override
  Future<void> updateAbsenceThreshold(int threshold) =>
      remoteDataSource.updateAbsenceThreshold(threshold);

  @override
  Future<List<ThresholdAlertEntity>> getStudentsAboveThreshold() =>
      remoteDataSource.getStudentsAboveThreshold();

  @override
  Future<List<Map<String, dynamic>>> getGlobalAbsenceStats() =>
      remoteDataSource.getGlobalAbsenceStats();

  @override
  Future<List<AuditLogEntity>> getAuditLogs({String? tableFilter, int limit = 100}) =>
      remoteDataSource.getAuditLogs(tableFilter: tableFilter, limit: limit);

  @override
  Future<List<SessionEntity>> getClassSessions(String classId) =>
      remoteDataSource.getClassSessions(classId);

  @override
  Future<List<AttendanceEntity>> getSessionAttendances(String sessionId) =>
      remoteDataSource.getSessionAttendances(sessionId);
}


