import 'package:flutter/material.dart';
import 'package:projet_absence/presentation/screens/auth/auth_gate.dart';
import 'package:projet_absence/presentation/screens/auth/login_screen.dart';
import 'package:projet_absence/presentation/screens/auth/register_screen.dart';
import 'package:projet_absence/presentation/screens/director/director_home_screen.dart';
import 'package:projet_absence/presentation/screens/student/student_home_screen.dart';
import 'package:projet_absence/presentation/screens/teacher/teacher_home_screen.dart';

/// Named route constants and generator for the application.
class AppRouter {
  AppRouter._();

  static const String home = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String studentHome = '/student';
  static const String teacherHome = '/teacher';
  static const String directorHome = '/director';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case login:
        return MaterialPageRoute<void>(
          builder: (_) => const LoginScreen(),
          settings: settings,
        );
      case register:
        return MaterialPageRoute<void>(
          builder: (_) => const RegisterScreen(),
          settings: settings,
        );
      case studentHome:
        return MaterialPageRoute<void>(
          builder: (_) => const StudentHomeScreen(),
          settings: settings,
        );
      case teacherHome:
        return MaterialPageRoute<void>(
          builder: (_) => const TeacherHomeScreen(),
          settings: settings,
        );
      case directorHome:
        return MaterialPageRoute<void>(
          builder: (_) => const DirectorHomeScreen(),
          settings: settings,
        );
      case home:
      default:
        return MaterialPageRoute<void>(
          builder: (_) => const AuthGate(),
          settings: settings,
        );
    }
  }
}
