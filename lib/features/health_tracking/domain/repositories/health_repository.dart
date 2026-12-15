import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

abstract class HealthRepository {
  Future<Either<Failure, DailyHealthSummary>> getDailySummary({
    required String userId,
    required DateTime date,
  });

  Future<Either<Failure, List<DailyTrendPoint>>> getWaterTrend({
    required String userId,
    int days = 7,
  });

  Future<Either<Failure, List<DailyTrendPoint>>> getSleepTrend({
    required String userId,
    int days = 7,
  });

  Future<Either<Failure, List<WaterLog>>> getRecentWaterLogs(String userId);
  Future<Either<Failure, List<SleepLog>>> getRecentSleepLogs(String userId);
  Future<Either<Failure, List<WeightLog>>> getRecentWeightLogs(String userId);
  Future<Either<Failure, List<WorkoutLog>>> getRecentWorkouts(String userId);

  Future<Either<Failure, WaterLog>> addWaterLog({
    required String userId,
    required int amountMl,
    DateTime? loggedAt,
  });

  Future<Either<Failure, SleepLog>> addSleepLog({
    required String userId,
    required double durationHours,
    required int quality,
    required DateTime bedtime,
    required DateTime wakeTime,
  });

  Future<Either<Failure, WeightLog>> addWeightLog({
    required String userId,
    required double weightKg,
    String? note,
  });

  Future<Either<Failure, WorkoutLog>> addWorkoutLog({
    required String userId,
    required String activityType,
    required int durationSeconds,
    required int caloriesBurned,
    String? note,
  });

  Future<Either<Failure, Unit>> deleteLog({
    required String tableName,
    required String recordId,
  });
}
