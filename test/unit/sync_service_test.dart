import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/core/services/local_attendance_service.dart';
import 'package:projet_absence/core/services/sync_service.dart';
import 'package:projet_absence/data/datasources/remote/teacher_remote_datasource.dart';
import 'package:projet_absence/data/models/attendance_model.dart';

class MockLocalAttendanceService extends Mock
    implements LocalAttendanceService {}

class MockTeacherRemoteDataSource extends Mock
    implements TeacherRemoteDataSource {}

void main() {
  late MockLocalAttendanceService mockLocalService;
  late MockTeacherRemoteDataSource mockRemoteDataSource;
  late SyncService syncService;

  const testRecord = LocalAttendanceRecord(
    id: 'att-1',
    sessionId: 'sess-1',
    studentId: 'st-1',
    status: 'present',
    lat: 36.8,
    lng: 10.1,
    markedBy: 'teacher-1',
    createdAt: '2026-11-05T09:00:00Z',
    isSynced: false,
  );

  setUp(() {
    mockLocalService = MockLocalAttendanceService();
    mockRemoteDataSource = MockTeacherRemoteDataSource();
    syncService = SyncService(
      localAttendanceService: mockLocalService,
      remoteDataSource: mockRemoteDataSource,
    );
  });

  group('SyncService', () {
    test('syncNow uploads unsynced attendances and marks them synced',
        () async {
      when(() => mockLocalService.getUnsyncedAttendances())
          .thenAnswer((_) async => [testRecord]);

      when(
        () => mockRemoteDataSource.markAttendance(
          sessionId: 'sess-1',
          studentId: 'st-1',
          status: 'present',
          lat: 36.8,
          lng: 10.1,
        ),
      ).thenAnswer(
        (_) async => const AttendanceModel(
          id: 'att-1',
          sessionId: 'sess-1',
          studentId: 'st-1',
          status: 'present',
          lat: 36.8,
          lng: 10.1,
        ),
      );

      when(() => mockLocalService.markAsSynced(['att-1']))
          .thenAnswer((_) async {});

      final syncedCount = await syncService.syncNow();

      expect(syncedCount, 1);
      verify(() => mockLocalService.markAsSynced(['att-1'])).called(1);
    });

    test('syncNow returns 0 when no unsynced records exist', () async {
      when(() => mockLocalService.getUnsyncedAttendances())
          .thenAnswer((_) async => []);

      final count = await syncService.syncNow();
      expect(count, 0);
      verifyNever(() => mockLocalService.markAsSynced(any()));
    });
  });
}

