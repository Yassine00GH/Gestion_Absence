import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet_absence/core/constants/app_constants.dart';
import 'package:projet_absence/main.dart';

void main() {
  testWidgets(
    'AbsenceApp displays French title, subtitle, and status badge on startup',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbsenceApp());

      expect(find.text(AppConstants.appTitle), findsWidgets);
      expect(find.text(AppConstants.appSubtitle), findsOneWidget);
      expect(find.byIcon(Icons.fact_check_outlined), findsOneWidget);
      expect(
        find.text('Environnement initialisé (Phase 0)'),
        findsOneWidget,
      );
    },
  );
}
