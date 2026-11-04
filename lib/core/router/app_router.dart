import 'package:flutter/material.dart';
import 'package:projet_absence/core/constants/app_constants.dart';

/// Named route constants and generator for the application.
class AppRouter {
  AppRouter._();

  static const String home = '/';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
      default:
        return MaterialPageRoute<void>(
          builder: (_) => const PhaseZeroHomeScreen(),
          settings: settings,
        );
    }
  }
}

/// Initial home screen for Phase 0 verifying theme, French UI, and setup.
class PhaseZeroHomeScreen extends StatelessWidget {
  const PhaseZeroHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appTitle),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.fact_check_outlined,
                    size: 64,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppConstants.appTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppConstants.appSubtitle,
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  Chip(
                    avatar: Icon(
                      Icons.check_circle_outline,
                      color: theme.colorScheme.secondary,
                    ),
                    label: const Text('Environnement initialisé (Phase 0)'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
