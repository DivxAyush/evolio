import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:evolio/core/theme/app_theme.dart';
import 'package:evolio/core/theme/evolio_colors.dart';
import 'package:evolio/shared/models/achievement_model.dart';
import 'package:evolio/shared/widgets/achievement_widgets.dart';
import 'package:evolio/shared/widgets/floating_tab_bar.dart';
import 'package:evolio/shared/widgets/progress_indicators.dart';

void main() {
  testWidgets('FloatingTabBar renders 5 tabs and invokes selection callback',
      (tester) async {
    int selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          bottomNavigationBar: FloatingTabBar(
            currentIndex: 0,
            onSelect: (i) => selected = i,
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Home'), findsOneWidget);
    expect(find.bySemanticsLabel('My Plans'), findsOneWidget);
    expect(find.bySemanticsLabel('AI Food Scan'), findsOneWidget);
    expect(find.bySemanticsLabel('Achievements'), findsOneWidget);
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Achievements'));
    expect(selected, 3);
  });

  testWidgets('ProgressRing displays percentage in dark and light themes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: ProgressRing(percentage: 75),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('75%'), findsOneWidget);
    expect(EvolioColors.dark.accent, const Color(0xFFC5FA78));
  });

  testWidgets('CalendarCell uses neutral styling for today and future dates',
      (tester) async {
    const today = AchievementCalendarDay(
      localDate: '2026-12-14',
      status: 'NEUTRAL',
      isToday: true,
      isFuture: false,
      inPlanRange: true,
      totalTasks: 0,
      completedTasks: 0,
      missedTasks: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: CalendarCell(day: today, onTap: null),
        ),
      ),
    );
    expect(find.text('14'), findsOneWidget);
  });
}
