import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:projet_absence/core/services/local_attendance_service.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late LocalAttendanceService localService;

  const testAttendance1 = AttendanceEntity(
    id: 'att-uuid-1',
    sessionId: 'sess-1',
    studentId: 'st-1',
    status: 'present',
    lat: 36.8065,
    lng: 10.1815,
    markedBy: 'teacher-1',
  );

  const testAttendance2 = AttendanceEntity(
    id: 'att-uuid-2',
    sessionId: 'sess-1',
    studentId: 'st-2',
    status: 'absent',
    markedBy: 'teacher-1',
  );

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    localService = LocalAttendanceService(database: db);
    await localService.initDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  group('LocalAttendanceService (sqflite memory)', () {
    test('saveAttendance saves record with is_synced flag', () async {
      await localService.saveAttendance(testAttendance1, isSynced: false);

      final sessionList =
          await localService.getAttendancesForSession('sess-1');
      expect(sessionList.length, 1);
      expect(sessionList.first.id, 'att-uuid-1');
      expect(sessionList.first.status, 'present');
      expect(sessionList.first.lat, 36.8065);
      expect(sessionList.first.lng, 10.1815);

      final unsynced = await localService.getUnsyncedAttendances();
      expect(unsynced.length, 1);
      expect(unsynced.first.id, 'att-uuid-1');
      expect(unsynced.first.isSynced, isFalse);
    });

    test('unique constraint replaces attendance for same session and student',
        () async {
      await localService.saveAttendance(testAttendance1, isSynced: false);

      final updated = testAttendance1.copyWith(status: 'late');
      await localService.saveAttendance(updated, isSynced: false);

      final sessionList =
          await localService.getAttendancesForSession('sess-1');
      expect(sessionList.length, 1);
      expect(sessionList.first.status, 'late');
    });

    test('markAsSynced updates is_synced to true', () async {
      await localService.saveAttendance(testAttendance1, isSynced: false);
      await localService.saveAttendance(testAttendance2, isSynced: false);

      var unsynced = await localService.getUnsyncedAttendances();
      expect(unsynced.length, 2);

      await localService.markAsSynced(['att-uuid-1']);

      unsynced = await localService.getUnsyncedAttendances();
      expect(unsynced.length, 1);
      expect(unsynced.first.id, 'att-uuid-2');
    });
  });
}

