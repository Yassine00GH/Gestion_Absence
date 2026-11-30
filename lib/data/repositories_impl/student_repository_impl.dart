import 'package:projet_absence/core/services/geolocation_service.dart';
import 'package:projet_absence/data/datasources/remote/student_remote_datasource.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';
import 'package:projet_absence/domain/repositories/student_repository.dart';

class StudentRepositoryImpl implements StudentRepository {
  final StudentRemoteDataSource remoteDataSource;
  final GeolocationService? geolocationService;

  const StudentRepositoryImpl({
    required this.remoteDataSource,
    this.geolocationService,
  });

  @override
  Future<List<SessionEntity>> getMySchedule() =>
      remoteDataSource.getMySchedule();

  @override
  Future<List<AttendanceEntity>> getMyAttendances() =>
      remoteDataSource.getMyAttendances();

  @override
  Future<List<StudentSubjectStatEntity>> getMyAbsenceStats() =>
      remoteDataSource.getMyAbsenceStats();

  @override
  Future<AttendanceEntity> checkIn({
    required String sessionId,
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

    return remoteDataSource.checkIn(
      sessionId: sessionId,
      lat: finalLat,
      lng: finalLng,
    );
  }

  @override
  Stream<List<AttendanceEntity>> streamSessionAttendances(String sessionId) =>
      remoteDataSource.streamSessionAttendances(sessionId);
}
