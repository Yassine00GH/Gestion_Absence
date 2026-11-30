import 'package:projet_absence/data/datasources/remote/teacher_absence_remote_datasource.dart';
import 'package:projet_absence/domain/entities/teacher_absence_entity.dart';
import 'package:projet_absence/domain/repositories/teacher_absence_repository.dart';

class TeacherAbsenceRepositoryImpl implements TeacherAbsenceRepository {
  final TeacherAbsenceRemoteDataSource remoteDataSource;

  const TeacherAbsenceRepositoryImpl({required this.remoteDataSource});

  @override
  Future<int> applyExpiredPenalties() =>
      remoteDataSource.applyExpiredPenalties();

  @override
  Future<List<TeacherAbsenceEntity>> getAllTeacherAbsences() =>
      remoteDataSource.getAllTeacherAbsences();

  @override
  Future<List<TeacherAbsenceEntity>> getMyTeacherAbsences() =>
      remoteDataSource.getMyTeacherAbsences();

  @override
  Future<TeacherAbsenceEntity> recordTeacherAbsence({
    required String teacherId,
    required DateTime absenceDate,
    required double penaltyAmount,
    String? sessionId,
    String? directorComment,
  }) =>
      remoteDataSource.recordTeacherAbsence(
        teacherId: teacherId,
        absenceDate: absenceDate,
        penaltyAmount: penaltyAmount,
        sessionId: sessionId,
        directorComment: directorComment,
      );

  @override
  Future<TeacherAbsenceEntity> submitTeacherJustification({
    required String absenceId,
    required String reason,
    List<int>? fileBytes,
    String? fileName,
  }) =>
      remoteDataSource.submitTeacherJustification(
        absenceId: absenceId,
        reason: reason,
        fileBytes: fileBytes,
        fileName: fileName,
      );

  @override
  Future<TeacherAbsenceEntity> reviewTeacherJustification({
    required String absenceId,
    required bool accept,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  }) =>
      remoteDataSource.reviewTeacherJustification(
        absenceId: absenceId,
        accept: accept,
        teacherId: teacherId,
        penaltyAmount: penaltyAmount,
        directorComment: directorComment,
      );

  @override
  Future<TeacherAbsenceEntity> applyFinancialPenalty({
    required String absenceId,
    required String teacherId,
    required double penaltyAmount,
    String? directorComment,
  }) =>
      remoteDataSource.applyFinancialPenalty(
        absenceId: absenceId,
        teacherId: teacherId,
        penaltyAmount: penaltyAmount,
        directorComment: directorComment,
      );

  @override
  Future<void> deleteTeacherAbsence(String absenceId) =>
      remoteDataSource.deleteTeacherAbsence(absenceId);
}
