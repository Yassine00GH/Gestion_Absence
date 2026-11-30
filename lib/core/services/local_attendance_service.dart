import 'package:path/path.dart' as p;
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Representation of an attendance row stored in the local SQLite database.
class LocalAttendanceRecord {
  final String id;
  final String sessionId;
  final String studentId;
  final String status;
  final double? lat;
  final double? lng;
  final String? markedBy;
  final String createdAt;
  final bool isSynced;

  const LocalAttendanceRecord({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.status,
    this.lat,
    this.lng,
    this.markedBy,
    required this.createdAt,
    required this.isSynced,
  });

  AttendanceEntity toEntity({String? studentName}) {
    return AttendanceEntity(
      id: id,
      sessionId: sessionId,
      studentId: studentId,
      studentName: studentName,
      status: status,
      lat: lat,
      lng: lng,
      markedBy: markedBy,
      createdAt: DateTime.tryParse(createdAt),
    );
  }

  factory LocalAttendanceRecord.fromMap(Map<String, dynamic> map) {
    return LocalAttendanceRecord(
      id: map['id'] as String,
      sessionId: map['session_id'] as String,
      studentId: map['student_id'] as String,
      status: map['status'] as String,
      lat: (map['lat'] as num?)?.toDouble(),
      lng: (map['lng'] as num?)?.toDouble(),
      markedBy: map['marked_by'] as String?,
      createdAt: map['created_at'] as String,
      isSynced: (map['is_synced'] as int? ?? 0) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'session_id': sessionId,
      'student_id': studentId,
      'status': status,
      'lat': lat,
      'lng': lng,
      'marked_by': markedBy,
      'created_at': createdAt,
      'is_synced': isSynced ? 1 : 0,
    };
  }
}

/// Offline-first SQLite service for saving roll call attendances locally before remote sync.
class LocalAttendanceService {
  Database? _db;
  static const String tableName = 'local_attendances';
  static const _uuid = Uuid();

  LocalAttendanceService({Database? database}) : _db = database;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await initDatabase();
    return _db!;
  }

  Future<Database> initDatabase() async {
    if (_db != null) {
      await _createTable(_db!);
      return _db!;
    }

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'projet_absence_local.db');

    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await _createTable(db);
      },
    );
    _db = db;
    return db;
  }

  Future<void> _createTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableName (
        id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        student_id TEXT NOT NULL,
        status TEXT NOT NULL,
        lat REAL,
        lng REAL,
        marked_by TEXT,
        created_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        UNIQUE(session_id, student_id) ON CONFLICT REPLACE
      )
    ''');
  }

  /// Saves or updates attendance record in local SQLite. Client-side UUID is guaranteed.
  Future<void> saveAttendance(
    AttendanceEntity attendance, {
    required bool isSynced,
  }) async {
    final db = await database;
    final recordId = attendance.id.isEmpty ? _uuid.v4() : attendance.id;
    final createdAtIso = attendance.createdAt?.toIso8601String() ??
        DateTime.now().toUtc().toIso8601String();

    final record = LocalAttendanceRecord(
      id: recordId,
      sessionId: attendance.sessionId,
      studentId: attendance.studentId,
      status: attendance.status,
      lat: attendance.lat,
      lng: attendance.lng,
      markedBy: attendance.markedBy,
      createdAt: createdAtIso,
      isSynced: isSynced,
    );

    await db.insert(
      tableName,
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Returns all attendances for a given session.
  Future<List<AttendanceEntity>> getAttendancesForSession(
    String sessionId,
  ) async {
    final db = await database;
    final maps = await db.query(
      tableName,
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );

    return maps
        .map((map) => LocalAttendanceRecord.fromMap(map).toEntity())
        .toList();
  }

  /// Returns all records that have not yet been synced to Supabase (`is_synced = 0`).
  Future<List<LocalAttendanceRecord>> getUnsyncedAttendances() async {
    final db = await database;
    final maps = await db.query(
      tableName,
      where: 'is_synced = 0',
      orderBy: 'created_at ASC',
    );

    return maps.map((map) => LocalAttendanceRecord.fromMap(map)).toList();
  }

  /// Returns the number of unsynced records for a specific session.
  Future<int> getUnsyncedCountForSession(String sessionId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM $tableName WHERE session_id = ? AND is_synced = 0',
      [sessionId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Marks the specified attendance IDs as synced in the local database.
  Future<void> markAsSynced(List<String> attendanceIds) async {
    if (attendanceIds.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(attendanceIds.length, '?').join(',');

    await db.rawUpdate(
      'UPDATE $tableName SET is_synced = 1 WHERE id IN ($placeholders)',
      attendanceIds,
    );
  }
}

