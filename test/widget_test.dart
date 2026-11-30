import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/core/constants/app_constants.dart';
import 'package:projet_absence/domain/repositories/auth_repository.dart';
import 'package:projet_absence/main.dart';
import 'package:projet_absence/presentation/providers/auth_provider.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  testWidgets(
    'AbsenceApp displays French title, subtitle, and LoginScreen when unauthenticated',
    (WidgetTester tester) async {
      final mockRepo = MockAuthRepository();
      final authProvider = AuthProvider(authRepository: mockRepo);

      await tester.pumpWidget(AbsenceApp(authProvider: authProvider));

      expect(find.text(AppConstants.appTitle), findsOneWidget);
      expect(find.text(AppConstants.appSubtitle), findsOneWidget);
      expect(find.byIcon(Icons.fact_check_outlined), findsOneWidget);
      expect(find.text('Se connecter'), findsOneWidget);
    },
  );
}
