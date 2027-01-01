import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/theme/app_theme.dart';
import 'package:lifeos/features/habits/presentation/widgets/habit_contribution_grid.dart';

void main() {
  testWidgets('HabitContributionGrid renders completions count and toggles day',
      (tester) async {
    DateTime? toggled;
    final today = DateTime(2027, 1, 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: LifeOsTheme.dark(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HabitContributionGrid(
              today: today,
              completedDateKeys: const {'2027-01-01', '2026-12-31'},
              onToggleDay: (day) => toggled = day,
            ),
          ),
        ),
      ),
    );

    expect(find.text('2 completions in the last year'), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget);
    expect(find.text('Wed'), findsOneWidget);
    expect(find.text('Fri'), findsOneWidget);

    // Tap today's square tooltip/cell.
    final todayTooltip = find.byTooltip('Jan 1, 2027 · Completed');
    expect(todayTooltip, findsOneWidget);
    await tester.tap(todayTooltip);
    await tester.pump();
    expect(toggled, today);
  });
}
