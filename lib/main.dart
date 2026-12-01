import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:projet_absence/core/constants/app_constants.dart';
import 'package:projet_absence/core/router/app_router.dart';
import 'package:projet_absence/core/services/geolocation_service.dart';
import 'package:projet_absence/core/services/local_attendance_service.dart';
import 'package:projet_absence/core/services/sync_service.dart';
import 'package:projet_absence/core/theme/app_theme.dart';
import 'package:projet_absence/data/datasources/remote/auth_remote_datasource.dart';
import 'package:projet_absence/data/datasources/remote/director_remote_datasource.dart';
import 'package:projet_absence/data/datasources/remote/justification_remote_datasource.dart';
import 'package:projet_absence/data/datasources/remote/student_remote_datasource.dart';
import 'package:projet_absence/data/datasources/remote/teacher_absence_remote_datasource.dart';
import 'package:projet_absence/data/datasources/remote/teacher_remote_datasource.dart';
import 'package:projet_absence/data/repositories_impl/auth_repository_impl.dart';
import 'package:projet_absence/data/repositories_impl/director_repository_impl.dart';
import 'package:projet_absence/data/repositories_impl/justification_repository_impl.dart';
import 'package:projet_absence/data/repositories_impl/student_repository_impl.dart';
import 'package:projet_absence/data/repositories_impl/teacher_absence_repository_impl.dart';
import 'package:projet_absence/data/repositories_impl/teacher_repository_impl.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/providers/director_provider.dart';
import 'package:projet_absence/presentation/providers/justification_provider.dart';
import 'package:projet_absence/presentation/providers/student_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_absence_provider.dart';
import 'package:projet_absence/presentation/providers/teacher_provider.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  final supabaseUrl = dotenv.env['SUPABASE_URL'];
  final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'];

  if (supabaseUrl == null ||
      supabaseUrl.isEmpty ||
      supabaseAnonKey == null ||
      supabaseAnonKey.isEmpty) {
    throw StateError(
      'Les variables SUPABASE_URL et SUPABASE_ANON_KEY doivent être définies dans le fichier .env.',
    );
  }

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );

  final client = Supabase.instance.client;

  // Local SQLite and Geolocation services (Phase 5)
  // SQLite (sqflite) is mobile-only; on Flutter Web, operate directly against Supabase.
  LocalAttendanceService? localAttendanceService;
  if (!kIsWeb) {
    try {
      localAttendanceService = LocalAttendanceService();
      await localAttendanceService.initDatabase();
    } catch (_) {
      localAttendanceService = null;
    }
  }

  const geolocationService = GeolocatorServiceImpl();

  final authRepository = AuthRepositoryImpl(
    remoteDataSource: SupabaseAuthRemoteDataSource(client: client),
  );

  final directorRepository = DirectorRepositoryImpl(
    remoteDataSource: SupabaseDirectorRemoteDataSource(client: client),
  );

  final teacherRemoteDataSource =
      SupabaseTeacherRemoteDataSource(client: client);

  SyncService? syncService;
  if (localAttendanceService != null) {
    syncService = SyncService(
      localAttendanceService: localAttendanceService,
      remoteDataSource: teacherRemoteDataSource,
    )..startAutoSync();
  }

  final teacherRepository = TeacherRepositoryImpl(
    remoteDataSource: teacherRemoteDataSource,
    localAttendanceService: localAttendanceService,
    geolocationService: geolocationService,
  );

  final studentRepository = StudentRepositoryImpl(
    remoteDataSource: SupabaseStudentRemoteDataSource(client: client),
    geolocationService: geolocationService,
  );

  final justificationRepository = JustificationRepositoryImpl(
    remoteDataSource: SupabaseJustificationRemoteDataSource(client: client),
  );

  final teacherAbsenceRepository = TeacherAbsenceRepositoryImpl(
    remoteDataSource: SupabaseTeacherAbsenceRemoteDataSource(client: client),
  );

  final authProvider = AuthProvider(authRepository: authRepository)
    ..checkAuthStatus();

  final directorProvider =
      DirectorProvider(directorRepository: directorRepository);

  final teacherProvider = TeacherProvider(
    teacherRepository: teacherRepository,
    syncService: syncService,
    localAttendanceService: localAttendanceService,
  );

  final studentProvider =
      StudentProvider(studentRepository: studentRepository);

  final justificationProvider =
      JustificationProvider(justificationRepository: justificationRepository);

  final teacherAbsenceProvider =
      TeacherAbsenceProvider(repository: teacherAbsenceRepository);

  runApp(
    AbsenceApp(
      authProvider: authProvider,
      directorProvider: directorProvider,
      teacherProvider: teacherProvider,
      studentProvider: studentProvider,
      justificationProvider: justificationProvider,
      teacherAbsenceProvider: teacherAbsenceProvider,
    ),
  );
}

/// Root widget of the attendance management application.
class AbsenceApp extends StatelessWidget {
  final AuthProvider authProvider;
  final DirectorProvider? directorProvider;
  final TeacherProvider? teacherProvider;
  final StudentProvider? studentProvider;
  final JustificationProvider? justificationProvider;
  final TeacherAbsenceProvider? teacherAbsenceProvider;

  const AbsenceApp({
    super.key,
    required this.authProvider,
    this.directorProvider,
    this.teacherProvider,
    this.studentProvider,
    this.justificationProvider,
    this.teacherAbsenceProvider,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        if (directorProvider != null)
          ChangeNotifierProvider<DirectorProvider>.value(
            value: directorProvider!,
          ),
        if (teacherProvider != null)
          ChangeNotifierProvider<TeacherProvider>.value(
            value: teacherProvider!,
          ),
        if (studentProvider != null)
          ChangeNotifierProvider<StudentProvider>.value(
            value: studentProvider!,
          ),
        if (justificationProvider != null)
          ChangeNotifierProvider<JustificationProvider>.value(
            value: justificationProvider!,
          ),
        if (teacherAbsenceProvider != null)
          ChangeNotifierProvider<TeacherAbsenceProvider>.value(
            value: teacherAbsenceProvider!,
          ),
      ],
      child: MaterialApp(
        title: AppConstants.appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: AppRouter.home,
        onGenerateRoute: AppRouter.onGenerateRoute,
      ),
    );
  }
}
