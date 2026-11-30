import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:projet_absence/core/services/local_attendance_service.dart';
import 'package:projet_absence/data/datasources/remote/teacher_remote_datasource.dart';

/// Service responsible for synchronizing local offline attendances to Supabase.
class SyncService {
  final LocalAttendanceService localAttendanceService;
  final TeacherRemoteDataSource remoteDataSource;
  final Connectivity? connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;

  SyncService({
    required this.localAttendanceService,
    required this.remoteDataSource,
    this.connectivity,
  });

  /// Starts listening to network connectivity changes and auto-syncs when online.
  void startAutoSync({void Function(int count)? onSynced}) {
    final conn = connectivity ?? Connectivity();
    _connectivitySubscription?.cancel();
    _connectivitySubscription = conn.onConnectivityChanged.listen((results) async {
      final isOnline = results.any((r) => r != ConnectivityResult.none);
      if (isOnline) {
        final syncedCount = await syncNow();
        if (syncedCount > 0 && onSynced != null) {
          onSynced(syncedCount);
        }
      }
    });
  }

  /// Manually triggers immediate synchronization of all unsynced records.
  Future<int> syncNow() async {
    if (_isSyncing) return 0;
    _isSyncing = true;

    try {
      final unsynced = await localAttendanceService.getUnsyncedAttendances();
      if (unsynced.isEmpty) return 0;

      final syncedIds = <String>[];

      for (final record in unsynced) {
        try {
          await remoteDataSource.markAttendance(
            sessionId: record.sessionId,
            studentId: record.studentId,
            status: record.status,
            lat: record.lat,
            lng: record.lng,
          );
          syncedIds.add(record.id);
        } catch (_) {
          // If remote fails, record remains unsynced for next sync attempt
        }
      }

      if (syncedIds.isNotEmpty) {
        await localAttendanceService.markAsSynced(syncedIds);
      }

      return syncedIds.length;
    } finally {
      _isSyncing = false;
    }
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }
}

