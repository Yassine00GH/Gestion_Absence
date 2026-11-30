import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/domain/entities/class_entity.dart';
import 'package:projet_absence/domain/entities/profile.dart';
import 'package:projet_absence/domain/entities/subject_entity.dart';
import 'package:projet_absence/domain/entities/teaching_assignment_entity.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/domain/repositories/director_repository.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';

class MockDirectorRepository extends Mock implements DirectorRepository {}

void main() {
  late MockDirectorRepository mockRepository;
  late DirectorProvider provider;

  const testClass = ClassEntity(id: 'c1', name: 'DSI3-A');
  const testSubject = SubjectEntity(id: 's1', name: 'Flutter', code: 'DEV-FLUT');
  const testTeacher = Profile(
    id: 't1',
    email: 'prof@test.tn',
    fullName: 'Prof Test',
    role: UserRole.teacher,
    isActive: true,
  );
  const testStudent = Profile(
    id: 'st1',
    email: 'etudiant@test.tn',
    fullName: 'Etudiant Test',
    role: UserRole.student,
    isActive: true,
    classId: 'c1',
  );
  const testAssignment = TeachingAssignmentEntity(
    id: 'a1',
    teacherId: 't1',
    teacherName: 'Prof Test',
    subjectId: 's1',
    subjectName: 'Flutter',
    classId: 'c1',
    className: 'DSI3-A',
  );

  setUp(() {
    mockRepository = MockDirectorRepository();
    provider = DirectorProvider(directorRepository: mockRepository);
  });

  group('DirectorProvider', () {
    test('loadAll fetches classes, subjects, assignments and accounts', () async {
      when(() => mockRepository.getClasses()).thenAnswer((_) async => [testClass]);
      when(() => mockRepository.getSubjects()).thenAnswer((_) async => [testSubject]);
      when(() => mockRepository.getTeachingAssignments()).thenAnswer((_) async => [testAssignment]);
      when(() => mockRepository.getAllProfiles()).thenAnswer((_) async => [testTeacher, testStudent]);

      await provider.loadAll();

      expect(provider.isLoading, isFalse);
      expect(provider.classes.length, 1);
      expect(provider.subjects.length, 1);
      expect(provider.assignments.length, 1);
      expect(provider.profiles.length, 2);
      expect(provider.errorMessage, isNull);
    });

    test('createClass adds a new class to list', () async {
      when(() => mockRepository.createClass('DSI3-B')).thenAnswer(
        (_) async => const ClassEntity(id: 'c2', name: 'DSI3-B'),
      );

      final success = await provider.createClass('DSI3-B');

      expect(success, isTrue);
      expect(provider.classes.any((c) => c.name == 'DSI3-B'), isTrue);
    });

    test('toggleUserActive updates profile status in state', () async {
      when(() => mockRepository.toggleUserStatus(userId: 'st1', isActive: false))
          .thenAnswer((_) async => testStudent.copyWith(isActive: false));

      provider.setProfilesForTesting([testStudent]);
      final success = await provider.toggleUserStatus(userId: 'st1', isActive: false);

      expect(success, isTrue);
      expect(provider.profiles.first.isActive, isFalse);
    });

    test('assignStudentToClass updates student classId', () async {
      when(() => mockRepository.assignStudentToClass(studentId: 'st1', classId: 'c2'))
          .thenAnswer((_) async => testStudent.copyWith(classId: 'c2'));

      provider.setProfilesForTesting([testStudent]);
      final success = await provider.assignStudentToClass(studentId: 'st1', classId: 'c2');

      expect(success, isTrue);
      expect(provider.profiles.first.classId, 'c2');
    });
  });
}

