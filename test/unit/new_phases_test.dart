import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/data/models/audit_log_model.dart';
import 'package:projet_absence/domain/entities/attendance_entity.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/repositories/director_repository.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';

class MockDirectorRepository extends Mock implements DirectorRepository {}

void main() {
  group('Phase 2: AuditLogModel & Entity tests', () {
    test('AuditLogModel correctly deserializes json and computes labels', () {
      final json = {
        'id': 'log-1',
        'table_name': 'attendances',
        'record_id': 'att-123',
        'action': 'UPDATE',
        'actor_id': 'usr-teacher-1',
        'actor_role': 'teacher',
        'actor_name': 'Prof Karim',
        'old_data': {'status': 'absent'},
        'new_data': {'status': 'present'},
        'created_at': '2026-11-06T10:15:30Z',
      };

      final log = AuditLogModel.fromJson(json);

      expect(log.id, 'log-1');
      expect(log.tableName, 'attendances');
      expect(log.tableLabelFr, 'Présence');
      expect(log.action, 'UPDATE');
      expect(log.actionLabelFr, 'Modification');
      expect(log.actorRoleFr, 'Enseignant');
      expect(log.actorName, 'Prof Karim');
      expect(log.oldData?['status'], 'absent');
      expect(log.newData?['status'], 'present');
      expect(log.formattedDate, isNotEmpty);
    });

    test('AuditLogModel handles INSERT and DELETE on justifications', () {
      final insertLog = AuditLogModel.fromJson({
        'id': 'log-2',
        'table_name': 'justifications',
        'record_id': 'jst-1',
        'action': 'INSERT',
        'actor_id': 'usr-student-1',
        'actor_role': 'student',
        'created_at': '2026-11-06T11:00:00Z',
      });
      expect(insertLog.actionLabelFr, 'Création');
      expect(insertLog.tableLabelFr, 'Justificatif / Réclamation');
      expect(insertLog.actorRoleFr, 'Étudiant');

      final deleteLog = AuditLogModel.fromJson({
        'id': 'log-3',
        'table_name': 'other_table',
        'record_id': 'x',
        'action': 'DELETE',
        'actor_id': 'usr-dir',
        'actor_role': 'director',
        'created_at': '2026-11-06T11:00:00Z',
      });
      expect(deleteLog.actionLabelFr, 'Suppression');
      expect(deleteLog.actorRoleFr, 'Directeur');
    });
  });

  group('Phase 3: AttendanceEntity Validation Statuses', () {
    test('isAutoDeclared, isValidated, isCorrected flags operate accurately', () {
      const autoDeclared = AttendanceEntity(
        id: '1',
        sessionId: 's',
        studentId: 'st',
        status: 'present',
        validationStatus: 'auto_declared',
      );
      expect(autoDeclared.isAutoDeclared, true);
      expect(autoDeclared.isValidated, false);
      expect(autoDeclared.isCorrected, false);
      expect(autoDeclared.validationStatusLabelFr, 'Auto-déclaré (en attente)');

      const validated = AttendanceEntity(
        id: '2',
        sessionId: 's',
        studentId: 'st',
        status: 'present',
        validationStatus: 'validated',
      );
      expect(validated.isAutoDeclared, false);
      expect(validated.isValidated, true);
      expect(validated.isCorrected, false);
      expect(validated.validationStatusLabelFr, "Validé par l'enseignant");

      const corrected = AttendanceEntity(
        id: '3',
        sessionId: 's',
        studentId: 'st',
        status: 'absent',
        validationStatus: 'corrected',
      );
      expect(corrected.isCorrected, true);
      expect(corrected.validationStatusLabelFr, "Corrigé par l'enseignant");
    });
  });

  group('Phase 5: DirectorProvider Period & Class Filters', () {
    late MockDirectorRepository mockRepo;
    late DirectorProvider provider;

    setUp(() {
      mockRepo = MockDirectorRepository();
      provider = DirectorProvider(directorRepository: mockRepo);
    });

    test('filteredGlobalStats filters by selected class correctly', () async {
      when(() => mockRepo.getClasses()).thenAnswer(
        (_) async => [
          const ClassEntity(id: 'c1', name: 'DSI3-A'),
          const ClassEntity(id: 'c2', name: 'DSI3-B'),
        ],
      );
      when(() => mockRepo.getSubjects()).thenAnswer((_) async => []);
      when(() => mockRepo.getTeachingAssignments()).thenAnswer((_) async => []);
      when(() => mockRepo.getAllProfiles()).thenAnswer((_) async => []);
      when(() => mockRepo.getAbsenceThreshold()).thenAnswer((_) async => 3);
      when(() => mockRepo.getStudentsAboveThreshold()).thenAnswer((_) async => []);
      when(() => mockRepo.getGlobalAbsenceStats()).thenAnswer(
        (_) async => [
          {'subject_name': 'Flutter', 'class_name': 'DSI3-A', 'absence_rate_percent': 10.0},
          {'subject_name': 'SOA', 'class_name': 'DSI3-B', 'absence_rate_percent': 25.0},
        ],
      );
      when(() => mockRepo.getAuditLogs(tableFilter: any(named: 'tableFilter')))
          .thenAnswer((_) async => []);

      await provider.loadAll();

      // No filter: returns all 2 items
      expect(provider.filteredGlobalStats.length, 2);

      // Filter by c1 (DSI3-A)
      provider.setClassFilter('c1');
      expect(provider.filteredGlobalStats.length, 1);
      expect(provider.filteredGlobalStats.first['class_name'], 'DSI3-A');

      // Filter by c2 (DSI3-B)
      provider.setClassFilter('c2');
      expect(provider.filteredGlobalStats.length, 1);
      expect(provider.filteredGlobalStats.first['class_name'], 'DSI3-B');

      // Reset filter
      provider.setClassFilter(null);
      expect(provider.filteredGlobalStats.length, 2);
    });

    test('setPeriod updates selectedPeriod in provider', () {
      expect(provider.selectedPeriod, 'all');
      provider.setPeriod('month');
      expect(provider.selectedPeriod, 'month');
      provider.setPeriod('semester');
      expect(provider.selectedPeriod, 'semester');
    });
  });
}
