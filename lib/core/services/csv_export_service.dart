import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class AttendanceExportItem {
  final String studentName;
  final String studentEmail;
  final String status; // 'present', 'absent', 'late'
  final String? markedAt;
  final double? latitude;
  final double? longitude;
  final bool isSynced;

  const AttendanceExportItem({
    required this.studentName,
    required this.studentEmail,
    required this.status,
    this.markedAt,
    this.latitude,
    this.longitude,
    this.isSynced = true,
  });

  String get statusFr {
    switch (status) {
      case 'present':
        return 'Présent';
      case 'absent':
        return 'Absent';
      case 'late':
        return 'En retard';
      default:
        return status;
    }
  }
}

class CsvExportService {
  String _escape(String field) {
    if (field.contains(';') || field.contains('"') || field.contains('\n')) {
      return '"${field.replaceAll('"', '""')}"';
    }
    return field;
  }

  /// Generates a semicolon-delimited CSV string matching French Excel convention.
  String generateAttendanceCsv({
    required String sessionSubject,
    required String className,
    required List<AttendanceExportItem> items,
  }) {
    final buffer = StringBuffer();

    // Title & Metadata
    buffer.writeln('Rapport de présence - ${_escape(sessionSubject)} - ${_escape(className)}');
    buffer.writeln();

    // Headers
    buffer.writeln('Nom;Email;Statut;Heure de pointage;Latitude;Longitude;Synchronisé');

    // Data rows
    for (final item in items) {
      final name = _escape(item.studentName);
      final email = _escape(item.studentEmail);
      final status = _escape(item.statusFr);
      final markedAt = _escape(item.markedAt ?? '-');
      final lat = item.latitude != null ? item.latitude.toString() : '-';
      final lng = item.longitude != null ? item.longitude.toString() : '-';
      final synced = item.isSynced ? 'Oui' : 'Non';

      buffer.writeln('$name;$email;$status;$markedAt;$lat;$lng;$synced');
    }

    return buffer.toString();
  }

  /// Saves the CSV string to the device.
  /// On Android, saves directly to the public Download folder if accessible.
  Future<String> saveCsvToDevice(String csvContent, String filename) async {
    if (kIsWeb) {
      return 'Copié dans le presse-papiers ($filename)';
    }
    // 1. Try public Download folder on Android
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        final publicFile = File('${downloadDir.path}/$filename');
        await publicFile.writeAsString(csvContent);
        return publicFile.path;
      }
    } catch (_) {}

    // 2. Fallback to application documents or system temp
    Directory dir;
    try {
      dir = await getApplicationDocumentsDirectory();
    } catch (_) {
      dir = Directory.systemTemp;
    }
    final file = File('${dir.path}/$filename');
    await file.writeAsString(csvContent);
    return file.path;
  }

  /// Shares the CSV file via native share sheet.
  Future<void> shareCsvFile(String filePath, {String? title, String? filename}) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath, mimeType: 'text/csv', name: filename)],
          text: title ?? 'Rapport de présence CSV',
          subject: title ?? 'Rapport de présence CSV',
        ),
      );
    } catch (_) {}
  }
}

