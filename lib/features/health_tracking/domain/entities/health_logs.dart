import 'package:equatable/equatable.dart';

class WaterLog extends Equatable {
  const WaterLog({
    required this.id,
    required this.userId,
    required this.amountMl,
    required this.loggedAt,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final int amountMl;
  final DateTime loggedAt;
  final bool isSynced;

  @override
  List<Object?> get props => [id, userId, amountMl, loggedAt, isSynced];
}

class SleepLog extends Equatable {
  const SleepLog({
    required this.id,
    required this.userId,
    required this.durationHours,
    required this.quality,
    required this.bedtime,
    required this.wakeTime,
    required this.loggedAt,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final double durationHours;
  final int quality; // 1..5
  final DateTime bedtime;
  final DateTime wakeTime;
  final DateTime loggedAt;
  final bool isSynced;

  @override
  List<Object?> get props =>
      [id, userId, durationHours, quality, bedtime, wakeTime, loggedAt, isSynced];
}

class WeightLog extends Equatable {
  const WeightLog({
    required this.id,
    required this.userId,
    required this.weightKg,
    required this.loggedAt,
    this.note,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final double weightKg;
  final String? note;
  final DateTime loggedAt;
  final bool isSynced;

  @override
  List<Object?> get props => [id, userId, weightKg, note, loggedAt, isSynced];
}

class WorkoutLog extends Equatable {
  const WorkoutLog({
    required this.id,
    required this.userId,
    required this.activityType,
    required this.durationSeconds,
    required this.caloriesBurned,
    required this.loggedAt,
    this.note,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String activityType;
  final int durationSeconds;
  final int caloriesBurned;
  final String? note;
  final DateTime loggedAt;
  final bool isSynced;

  /// Estimates calories using standard MET formula: kcal = MET * weightKg * hours.
  static int estimateCalories({
    required String activityType,
    required int durationSeconds,
    required double weightKg,
  }) {
    final met = switch (activityType) {
      'Chạy bộ' => 8.5,
      'Đạp xe' => 7.0,
      'HIIT' => 9.0,
      'Gym' => 5.5,
      'Yoga' => 3.0,
      _ => 4.5,
    };
    final hours = durationSeconds / 3600.0;
    return (met * weightKg * hours).round();
  }

  @override
  List<Object?> get props => [
        id,
        userId,
        activityType,
        durationSeconds,
        caloriesBurned,
        note,
        loggedAt,
        isSynced,
      ];
}

class DailyTrendPoint extends Equatable {
  const DailyTrendPoint({
    required this.date,
    required this.value,
  });

  final DateTime date;
  final double value;

  @override
  List<Object?> get props => [date, value];
}

class DailyHealthSummary extends Equatable {
  const DailyHealthSummary({
    required this.date,
    required this.waterMl,
    required this.sleepHours,
    required this.caloriesIntake,
    required this.workoutMinutes,
    required this.caloriesBurned,
    required this.latestWeightKg,
    required this.pendingSyncCount,
  });

  final DateTime date;
  final int waterMl;
  final double sleepHours;
  final int caloriesIntake;
  final int workoutMinutes;
  final int caloriesBurned;
  final double? latestWeightKg;
  final int pendingSyncCount;

  @override
  List<Object?> get props => [
        date,
        waterMl,
        sleepHours,
        caloriesIntake,
        workoutMinutes,
        caloriesBurned,
        latestWeightKg,
        pendingSyncCount,
      ];
}
