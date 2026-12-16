import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

/// Kết quả tính chuỗi ngày duy trì thói quen (Habit Streak).
class HabitStreak extends Equatable {
  const HabitStreak({
    required this.waterGoalDays,
    required this.loggingDays,
    required this.todayWaterGoalMet,
    required this.windowDays,
    required this.waterGoalHistory,
  });

  static const empty = HabitStreak(
    waterGoalDays: 0,
    loggingDays: 0,
    todayWaterGoalMet: false,
    windowDays: 0,
    waterGoalHistory: [],
  );

  /// Số ngày liên tiếp uống đủ mục tiêu nước.
  final int waterGoalDays;

  /// Số ngày liên tiếp có ghi nhật ký (nước hoặc giấc ngủ).
  final int loggingDays;

  /// Hôm nay đã đạt mục tiêu nước hay chưa.
  final bool todayWaterGoalMet;

  /// Độ dài cửa sổ dữ liệu đã xét (mặc định 7 ngày).
  final int windowDays;

  /// Lịch sử đạt mục tiêu nước, từ cũ nhất -> hôm nay.
  final List<bool> waterGoalHistory;

  /// Chuỗi đã phủ kín toàn bộ cửa sổ dữ liệu => có thể còn dài hơn thực tế.
  bool get waterStreakCoversWindow =>
      windowDays > 0 && waterGoalDays >= windowDays;

  bool get loggingStreakCoversWindow =>
      windowDays > 0 && loggingDays >= windowDays;

  @override
  List<Object?> get props => [
        waterGoalDays,
        loggingDays,
        todayWaterGoalMet,
        windowDays,
        waterGoalHistory,
      ];
}

/// Tính chuỗi ngày liên tiếp từ dữ liệu xu hướng 7 ngày trong SQLite.
class HabitStreakCalculator {
  const HabitStreakCalculator._();

  /// Đếm số ngày liên tiếp đạt điều kiện, tính lùi từ hôm nay.
  ///
  /// [daysOldestToNewest] phần tử cuối là hôm nay. Vì hôm nay chưa kết thúc,
  /// nếu hôm nay chưa đạt thì chuỗi vẫn được giữ và đếm từ hôm qua.
  static int countConsecutive(List<bool> daysOldestToNewest) {
    if (daysOldestToNewest.isEmpty) return 0;
    var i = daysOldestToNewest.length - 1;
    if (!daysOldestToNewest[i]) i--;
    var count = 0;
    while (i >= 0 && daysOldestToNewest[i]) {
      count++;
      i--;
    }
    return count;
  }

  static HabitStreak fromTrends({
    required List<DailyTrendPoint> waterTrend,
    required List<DailyTrendPoint> sleepTrend,
    required int waterGoalMl,
  }) {
    if (waterTrend.isEmpty && sleepTrend.isEmpty) return HabitStreak.empty;

    final waterByDay = {
      for (final p in waterTrend) AppDateUtils.dayKey(p.date): p.value,
    };
    final sleepByDay = {
      for (final p in sleepTrend) AppDateUtils.dayKey(p.date): p.value,
    };
    final dayKeys = {...waterByDay.keys, ...sleepByDay.keys}.toList()..sort();

    final waterMet = [
      for (final key in dayKeys)
        waterGoalMl > 0 && (waterByDay[key] ?? 0) >= waterGoalMl,
    ];
    final logged = [
      for (final key in dayKeys)
        (waterByDay[key] ?? 0) > 0 || (sleepByDay[key] ?? 0) > 0,
    ];

    return HabitStreak(
      waterGoalDays: countConsecutive(waterMet),
      loggingDays: countConsecutive(logged),
      todayWaterGoalMet: waterMet.last,
      windowDays: dayKeys.length,
      waterGoalHistory: List.unmodifiable(waterMet),
    );
  }
}
