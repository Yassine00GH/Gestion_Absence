import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/session_entity.dart';
import 'package:projet_absence/domain/entities/student_stat_entity.dart';

/// Contract for student operations (timetable, check-in, statistics, and realtime attendances).
abstract class StudentRepository {
  Future<List<SessionEntity>> getMySchedule();
  Future<List<AttendanceEntity>> getMyAttendances();
  Future<List<StudentSubjectStatEntity>> getMyAbsenceStats();
  Future<AttendanceEntity> checkIn({
    required String sessionId,
    double? lat,
    double? lng,
  });
  Stream<List<AttendanceEntity>> streamSessionAttendances(String sessionId);
}

