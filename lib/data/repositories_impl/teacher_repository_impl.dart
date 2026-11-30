import 'package:projet_absence/core/services/geolocation_service.dart';
import 'package:projet_absence/core/services/local_attendance_service.dart';
import 'package:projet_absence/data/datasources/remote/teacher_remote_datasource.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/repositories/teacher_repository.dart';
import 'package:uuid/uuid.dart';

class TeacherRepositoryImpl implements TeacherRepository {
  final TeacherRemoteDataSource remoteDataSource;
  final LocalAttendanceService? localAttendanceService;
  final GeolocationService? geolocationService;
  static const _uuid = Uuid();

  const TeacherRepositoryImpl({
    required this.remoteDataSource,
    this.localAttendanceService,
    this.geolocationService,
  });

  @override
  Future<List<TeachingAssignmentEntity>> getMyAssignments() =>
      remoteDataSource.getMyAssignments();

  @override
  Future<List<SessionEntity>> getMySessions() =>
      remoteDataSource.getMySessions();

  @override
  Future<SessionEntity> createSession({
    required String classId,
    required String subjectId,
    required DateTime startsAt,
    required DateTime endsAt,
  }) =>
      remoteDataSource.createSession(
        classId: classId,
        subjectId: subjectId,
        startsAt: startsAt,
        endsAt: endsAt,
      );

  @override
  Future<SessionEntity> updateSessionStatus({
    required String sessionId,
    required String status,
  }) =>
      remoteDataSource.updateSessionStatus(
        sessionId: sessionId,
        status: status,
      );

  @override
  Future<void> deleteSession(String sessionId) =>
      remoteDataSource.deleteSession(sessionId);

  @override
  Future<List<Profile>> getClassStudents(String classId) =>
      remoteDataSource.getClassStudents(classId);

  @override
  Future<List<AttendanceEntity>> getSessionAttendances(String sessionId) async {
    try {
      final remoteList =
          await remoteDataSource.getSessionAttendances(sessionId);
      if (localAttendanceService != null) {
        for (final att in remoteList) {
          await localAttendanceService!.saveAttendance(att, isSynced: true);
        }
      }
      return remoteList;
    } catch (_) {
      if (localAttendanceService != null) {
        return await localAttendanceService!
            .getAttendancesForSession(sessionId);
      }
      rethrow;
    }
  }

  @override
  Future<AttendanceEntity> markAttendance({
    required String sessionId,
    required String studentId,
    required String status,
    double? lat,
    double? lng,
  }) async {
    double? finalLat = lat;
    double? finalLng = lng;

    if ((finalLat == null || finalLng == null) && geolocationService != null) {
      final loc = await geolocationService!.getCurrentLocation();
      if (loc != null) {
        finalLat = loc.lat;
        finalLng = loc.lng;
      }
    }

    final clientGeneratedId = _uuid.v4();
    final localRecord = AttendanceEntity(
      id: clientGeneratedId,
      sessionId: sessionId,
      studentId: studentId,
      status: status,
      lat: finalLat,
      lng: finalLng,
      createdAt: DateTime.now(),
    );

    if (localAttendanceService != null) {
      await localAttendanceService!
          .saveAttendance(localRecord, isSynced: false);
    }

    try {
      final remoteRecord = await remoteDataSource.markAttendance(
        sessionId: sessionId,
        studentId: studentId,
        status: status,
        lat: finalLat,
        lng: finalLng,
      );

      if (localAttendanceService != null) {
        await localAttendanceService!.markAsSynced([localRecord.id]);
      }

      return remoteRecord;
    } catch (_) {
      // Offline fallback: returns local record
      return localRecord;
    }
  }

  @override
  Future<void> validateAllSessionAttendances(String sessionId) =>
      remoteDataSource.validateAllSessionAttendances(sessionId);
}
