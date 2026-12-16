import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/services/habit_streak_calculator.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/habit_streak_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<DailyTrendPoint> _trend(List<double> values) {
  final days = AppDateUtils.lastNDays(values.length, anchor: DateTime(2026, 12, 16));
  return [
    for (var i = 0; i < values.length; i++)
      DailyTrendPoint(date: days[i], value: values[i]),
  ];
}

void main() {
  group('HabitStreakCalculator.countConsecutive', () {
    test('returns 0 for empty history', () {
      expect(HabitStreakCalculator.countConsecutive(const []), 0);
    });

    test('counts back from today when today is met', () {
      expect(
        HabitStreakCalculator.countConsecutive(
          [false, true, true, true],
        ),
        3,
      );
    });

    test('keeps streak alive when today is still in progress', () {
      expect(
        HabitStreakCalculator.countConsecutive(
          [true, true, true, false],
        ),
        3,
      );
    });

    test('streak breaks when yesterday was missed', () {
      expect(
        HabitStreakCalculator.countConsecutive(
          [true, true, false, false],
        ),
        0,
      );
    });
  });

  group('HabitStreakCalculator.fromTrends', () {
    test('computes water-goal and logging streaks from 7-day trends', () {
      final streak = HabitStreakCalculator.fromTrends(
        waterTrend: _trend([2000, 0, 2300, 2500, 2200, 2400, 500]),
        sleepTrend: _trend([0, 7, 0, 0, 0, 0, 0]),
        waterGoalMl: 2200,
      );

      expect(streak.waterGoalDays, 4); // 4 ngày trước hôm nay đạt >= 2200
      expect(streak.todayWaterGoalMet, isFalse);
      expect(streak.loggingDays, 7); // ngày 2 có ghi giấc ngủ
      expect(streak.windowDays, 7);
      expect(streak.waterStreakCoversWindow, isFalse);
      expect(streak.loggingStreakCoversWindow, isTrue);
      expect(
        streak.waterGoalHistory,
        [false, false, true, true, true, true, false],
      );
    });

    test('flags a streak that fills the whole window', () {
      final streak = HabitStreakCalculator.fromTrends(
        waterTrend: _trend(List.filled(7, 2500)),
        sleepTrend: const [],
        waterGoalMl: 2000,
      );
      expect(streak.waterGoalDays, 7);
      expect(streak.todayWaterGoalMet, isTrue);
      expect(streak.waterStreakCoversWindow, isTrue);
      expect(
        HabitStreakCard.formatDays(7, coversWindow: true),
        '7+ ngày',
      );
    });

    test('returns empty streak when there is no data', () {
      expect(
        HabitStreakCalculator.fromTrends(
          waterTrend: const [],
          sleepTrend: const [],
          waterGoalMl: 2000,
        ),
        HabitStreak.empty,
      );
    });
  });

  group('WaterCupCubit', () {
    test('defaults to 250 ml and persists a valid cup size', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cubit = WaterCupCubit(prefs);
      expect(cubit.state, WaterCupCubit.defaultCupMl);

      await cubit.setCupSize(350);
      expect(cubit.state, 350);
      expect(prefs.getInt(WaterCupCubit.prefsKey), 350);
      expect(WaterCupCubit(prefs).state, 350);
      await cubit.close();
    });

    test('ignores unsupported cup sizes and corrupted prefs', () async {
      SharedPreferences.setMockInitialValues({WaterCupCubit.prefsKey: 999});
      final prefs = await SharedPreferences.getInstance();
      final cubit = WaterCupCubit(prefs);
      expect(cubit.state, WaterCupCubit.defaultCupMl);

      await cubit.setCupSize(1000);
      expect(cubit.state, WaterCupCubit.defaultCupMl);
      await cubit.close();
    });
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
        'HabitStreakCard fits a 320px screen without overflow (${mode.name})',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final streak = HabitStreakCalculator.fromTrends(
        waterTrend: _trend(List.filled(7, 3000)),
        sleepTrend: _trend(List.filled(7, 8)),
        waterGoalMl: 2000,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [HabitStreakCard(streak: streak)],
            ),
          ),
        ),
      );

      expect(find.text('🔥 Chuỗi 7+ ngày'), findsOneWidget);
      expect(find.textContaining('hôm nay đã đạt'), findsOneWidget);
      expect(find.text('📝 7+ ngày ghi nhật ký'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
