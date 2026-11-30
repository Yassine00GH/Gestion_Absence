import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/core/services/csv_export_service.dart';
import 'package:projet_absence/domain/entities/threshold_alert_entity.dart';
import 'package:projet_absence/domain/repositories/director_repository.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';

class MockDirectorRepository extends Mock implements DirectorRepository {}

void main() {
  group('CsvExportService', () {
    late CsvExportService csvService;

    setUp(() {
      csvService = CsvExportService();
    });

    test('generateAttendanceCsv generates properly formatted CSV with headers and rows', () {
      final items = [
        const AttendanceExportItem(
          studentName: 'Alice Dupont',
          studentEmail: 'alice@test.com',
          status: 'present',
          markedAt: '05/11/2026 08:35',
          latitude: 36.8065,
          longitude: 10.1815,
          isSynced: true,
        ),
        const AttendanceExportItem(
          studentName: 'Bob Martin',
          studentEmail: 'bob@test.com',
          status: 'absent',
          markedAt: null,
          latitude: null,
          longitude: null,
          isSynced: true,
        ),
      ];

      final csv = csvService.generateAttendanceCsv(
        sessionSubject: 'Flutter Cross-Platform',
        className: 'DSI3-A',
        items: items,
      );

      expect(csv, contains('Rapport de présence - Flutter Cross-Platform - DSI3-A'));
      expect(csv, contains('Nom;Email;Statut;Heure de pointage;Latitude;Longitude;Synchronisé'));
      expect(csv, contains('Alice Dupont;alice@test.com;Présent;05/11/2026 08:35;36.8065;10.1815;Oui'));
      expect(csv, contains('Bob Martin;bob@test.com;Absent;-;-;-;Oui'));
    });
  });

  group('DirectorProvider Stats & Threshold', () {
    late MockDirectorRepository mockRepository;
    late DirectorProvider provider;

    setUp(() {
      mockRepository = MockDirectorRepository();
      provider = DirectorProvider(directorRepository: mockRepository);
    });

    test('loadStatsAndAlerts populates threshold and alert list', () async {
      when(() => mockRepository.getAbsenceThreshold()).thenAnswer((_) async => 4);
      when(() => mockRepository.getStudentsAboveThreshold()).thenAnswer((_) async => [
        const ThresholdAlertEntity(
          studentId: 's1',
          studentName: 'Alice Dupont',
          studentEmail: 'alice@test.com',
          className: 'DSI3-A',
          unjustifiedAbsences: 5,
          configuredThreshold: 4,
        ),
      ]);
      when(() => mockRepository.getGlobalAbsenceStats()).thenAnswer((_) async => [
        {'subject_name': 'Flutter', 'class_name': 'DSI3-A', 'absence_rate_percent': 12.5},
      ]);

      await provider.loadStatsAndAlerts();

      expect(provider.absenceThreshold, 4);
      expect(provider.thresholdAlerts.length, 1);
      expect(provider.thresholdAlerts.first.studentName, 'Alice Dupont');
      expect(provider.thresholdAlerts.first.unjustifiedAbsences, 5);
      expect(provider.globalStats.length, 1);
    });

    test('updateAbsenceThreshold updates local threshold and calls repository', () async {
      when(() => mockRepository.updateAbsenceThreshold(5)).thenAnswer((_) async {});
      when(() => mockRepository.getStudentsAboveThreshold()).thenAnswer((_) async => []);

      final success = await provider.setAbsenceThreshold(5);

      expect(success, true);
      expect(provider.absenceThreshold, 5);
      verify(() => mockRepository.updateAbsenceThreshold(5)).called(1);
    });
  });
}

