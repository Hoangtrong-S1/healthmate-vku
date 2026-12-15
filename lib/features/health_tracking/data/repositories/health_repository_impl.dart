import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/repositories/health_repository.dart';
import 'package:uuid/uuid.dart';

class HealthRepositoryImpl implements HealthRepository {
  const HealthRepositoryImpl({
    required HealthLocalDataSource localDataSource,
    required Uuid uuid,
  })  : _local = localDataSource,
        _uuid = uuid;

  final HealthLocalDataSource _local;
  final Uuid _uuid;

  @override
  Future<Either<Failure, DailyHealthSummary>> getDailySummary({
    required String userId,
    required DateTime date,
  }) async {
    try {
      final summary =
          await _local.getDailySummary(userId: userId, date: date);
      return Right(summary);
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải tổng quan sức khỏe: $e'));
    }
  }

  @override
  Future<Either<Failure, List<DailyTrendPoint>>> getWaterTrend({
    required String userId,
    int days = 7,
  }) async {
    try {
      return Right(await _local.getWaterTrend(userId: userId, days: days));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải biểu đồ nước uống: $e'));
    }
  }

  @override
  Future<Either<Failure, List<DailyTrendPoint>>> getSleepTrend({
    required String userId,
    int days = 7,
  }) async {
    try {
      return Right(await _local.getSleepTrend(userId: userId, days: days));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải biểu đồ giấc ngủ: $e'));
    }
  }

  @override
  Future<Either<Failure, List<WaterLog>>> getRecentWaterLogs(
    String userId,
  ) async {
    try {
      return Right(await _local.getRecentWaterLogs(userId));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải lịch sử nước uống: $e'));
    }
  }

  @override
  Future<Either<Failure, List<SleepLog>>> getRecentSleepLogs(
    String userId,
  ) async {
    try {
      return Right(await _local.getRecentSleepLogs(userId));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải lịch sử giấc ngủ: $e'));
    }
  }

  @override
  Future<Either<Failure, List<WeightLog>>> getRecentWeightLogs(
    String userId,
  ) async {
    try {
      return Right(await _local.getRecentWeightLogs(userId));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải lịch sử cân nặng: $e'));
    }
  }

  @override
  Future<Either<Failure, List<WorkoutLog>>> getRecentWorkouts(
    String userId,
  ) async {
    try {
      return Right(await _local.getRecentWorkouts(userId));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải lịch sử tập luyện: $e'));
    }
  }

  @override
  Future<Either<Failure, WaterLog>> addWaterLog({
    required String userId,
    required int amountMl,
    DateTime? loggedAt,
  }) async {
    try {
      final log = WaterLog(
        id: _uuid.v4(),
        userId: userId,
        amountMl: amountMl,
        loggedAt: loggedAt ?? DateTime.now(),
      );
      await _local.insertWaterLog(log);
      return Right(log);
    } catch (e) {
      return Left(DatabaseFailure('Không thể lưu nước uống: $e'));
    }
  }

  @override
  Future<Either<Failure, SleepLog>> addSleepLog({
    required String userId,
    required double durationHours,
    required int quality,
    required DateTime bedtime,
    required DateTime wakeTime,
  }) async {
    try {
      final log = SleepLog(
        id: _uuid.v4(),
        userId: userId,
        durationHours: durationHours,
        quality: quality,
        bedtime: bedtime,
        wakeTime: wakeTime,
        loggedAt: wakeTime,
      );
      await _local.insertSleepLog(log);
      return Right(log);
    } catch (e) {
      return Left(DatabaseFailure('Không thể lưu giấc ngủ: $e'));
    }
  }

  @override
  Future<Either<Failure, WeightLog>> addWeightLog({
    required String userId,
    required double weightKg,
    String? note,
  }) async {
    try {
      final log = WeightLog(
        id: _uuid.v4(),
        userId: userId,
        weightKg: weightKg,
        note: note,
        loggedAt: DateTime.now(),
      );
      await _local.insertWeightLog(log);
      return Right(log);
    } catch (e) {
      return Left(DatabaseFailure('Không thể lưu cân nặng: $e'));
    }
  }

  @override
  Future<Either<Failure, WorkoutLog>> addWorkoutLog({
    required String userId,
    required String activityType,
    required int durationSeconds,
    required int caloriesBurned,
    String? note,
  }) async {
    try {
      final log = WorkoutLog(
        id: _uuid.v4(),
        userId: userId,
        activityType: activityType,
        durationSeconds: durationSeconds,
        caloriesBurned: caloriesBurned,
        note: note,
        loggedAt: DateTime.now(),
      );
      await _local.insertWorkoutLog(log);
      return Right(log);
    } catch (e) {
      return Left(DatabaseFailure('Không thể lưu buổi tập: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteLog({
    required String tableName,
    required String recordId,
  }) async {
    try {
      await _local.softDelete(tableName: tableName, recordId: recordId);
      return const Right(unit);
    } catch (e) {
      return Left(DatabaseFailure('Không thể xóa bản ghi: $e'));
    }
  }
}
