import 'package:flutter/material.dart';
import 'package:projet_absence/domain/entities/user_role.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';
import 'package:projet_absence/presentation/screens/auth/login_screen.dart';
import 'package:projet_absence/presentation/screens/director/director_home_screen.dart';
import 'package:projet_absence/presentation/screens/student/student_home_screen.dart';
import 'package:projet_absence/presentation/screens/teacher/teacher_home_screen.dart';
import 'package:provider/provider.dart';

/// Root authentication gate routing users to their role-specific home screen or [LoginScreen].
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final profile = authProvider.currentProfile;

    if (authProvider.isLoading && profile == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              const Text('Chargement de la session...'),
              const SizedBox(height: 24),
              TextButton.icon(
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Passer à la connexion'),
                onPressed: () {
                  context.read<AuthProvider>().signOut();
                },
              ),
            ],
          ),
        ),
      );
    }

    if (profile == null || !profile.isActive) {
      return const LoginScreen();
    }

    switch (profile.role) {
      case UserRole.student:
        return const StudentHomeScreen();
      case UserRole.teacher:
        return const TeacherHomeScreen();
      case UserRole.director:
        return const DirectorHomeScreen();
    }
  }
}

