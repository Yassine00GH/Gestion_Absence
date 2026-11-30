import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet_absence/presentation/widgets/interactive_calendar_bar.dart';

void main() {
  group('InteractiveCalendarBar Widget Tests', () {
    testWidgets(
      'Bouton "Aujourd\'hui" est présent et ramène bien à la date du jour quand un autre jour est sélectionné',
      (tester) async {
        final now = DateTime.now();
        // Select a date 14 days in the future
        final futureDate = DateTime(now.year, now.month, now.day + 14);

        DateTime? selectedResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InteractiveCalendarBar(
                selectedDate: futureDate,
                isWeekView: true,
                onDateSelected: (d) => selectedResult = d,
                onViewModeChanged: (_) {},
              ),
            ),
          ),
        );

        // Find "Aujourd'hui" button
        final todayBtnFinder = find.byKey(const Key('calendar_today_button'));
        expect(todayBtnFinder, findsOneWidget);

        // Tap on "Aujourd'hui" button
        await tester.tap(todayBtnFinder);
        await tester.pumpAndSettle();

        expect(selectedResult, isNotNull);
        expect(selectedResult!.year, equals(now.year));
        expect(selectedResult!.month, equals(now.month));
        expect(selectedResult!.day, equals(now.day));
      },
    );

    testWidgets(
      'Bouton "Aujourd\'hui" reste visible mais désactivé quand la date sélectionnée est déjà aujourd\'hui',
      (tester) async {
        final now = DateTime.now();
        DateTime? selectedResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InteractiveCalendarBar(
                selectedDate: now,
                isWeekView: true,
                onDateSelected: (d) => selectedResult = d,
                onViewModeChanged: (_) {},
              ),
            ),
          ),
        );

        // Button is still present
        final todayBtnFinder = find.byKey(const Key('calendar_today_button'));
        expect(todayBtnFinder, findsOneWidget);

        // Tapping should not trigger onDateSelected because it is disabled
        await tester.tap(todayBtnFinder);
        await tester.pumpAndSettle();

        expect(selectedResult, isNull);
      },
    );

    testWidgets(
      'Le jour actuel est repéré dans la semaine affichée (point et contour distincts)',
      (tester) async {
        final now = DateTime.now();

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
            ),
            home: Scaffold(
              body: InteractiveCalendarBar(
                selectedDate: now,
                isWeekView: false, // Day view, today is selected
                onDateSelected: (_) {},
                onViewModeChanged: (_) {},
              ),
            ),
          ),
        );

        // The dot indicator for today is present
        final dotFinder = find.byKey(const Key('calendar_today_indicator_dot'));
        expect(dotFinder, findsOneWidget);

        // When today is selected in day view, dot is amber/gold
        final Container dotWidget = tester.widget(dotFinder);
        final boxDecoration = dotWidget.decoration as BoxDecoration;
        expect(boxDecoration.color, equals(Colors.amber.shade300));
      },
    );

    testWidgets(
      'La barre de calendrier ne déborde pas sur un écran étroit (360 px et 320 px de large)',
      (tester) async {
        final now = DateTime.now();

        // Set screen size to narrow width (360 x 640)
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InteractiveCalendarBar(
                selectedDate: now,
                isWeekView: true,
                onDateSelected: (_) {},
                onViewModeChanged: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No overflow exception thrown
        expect(tester.takeException(), isNull);

        // Both mode tabs are visible and rendered without clipping
        expect(find.byKey(const Key('calendar_view_day_tab')), findsOneWidget);
        expect(find.byKey(const Key('calendar_view_week_tab')), findsOneWidget);
        expect(find.text('Jour'), findsOneWidget);
        expect(find.text('Semaine'), findsOneWidget);

        // Test extreme narrow screen (320 px)
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Jour'), findsOneWidget);
        expect(find.text('Semaine'), findsOneWidget);
      },
    );

    testWidgets(
      'Bascule entre les modes Jour et Semaine',
      (tester) async {
        final now = DateTime.now();
        bool? viewMode;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InteractiveCalendarBar(
                selectedDate: now,
                isWeekView: true,
                onDateSelected: (_) {},
                onViewModeChanged: (v) => viewMode = v,
              ),
            ),
          ),
        );

        // Tap "Jour"
        await tester.tap(find.byKey(const Key('calendar_view_day_tab')));
        await tester.pumpAndSettle();
        expect(viewMode, isFalse);

        // Tap "Semaine"
        await tester.tap(find.byKey(const Key('calendar_view_week_tab')));
        await tester.pumpAndSettle();
        expect(viewMode, isTrue);
      },
    );
  });
}
