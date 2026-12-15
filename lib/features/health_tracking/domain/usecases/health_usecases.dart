import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/core/usecases/usecase.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/repositories/health_repository.dart';

class DailySummaryParams extends Equatable {
  const DailySummaryParams({required this.userId, required this.date});
  final String userId;
  final DateTime date;

  @override
  List<Object?> get props => [userId, date];
}

class GetDailyHealthSummaryUseCase
    implements UseCase<DailyHealthSummary, DailySummaryParams> {
  const GetDailyHealthSummaryUseCase(this._repository);
  final HealthRepository _repository;

  @override
  Future<Either<Failure, DailyHealthSummary>> call(DailySummaryParams params) =>
      _repository.getDailySummary(userId: params.userId, date: params.date);
}

class AddWaterParams extends Equatable {
  const AddWaterParams({required this.userId, required this.amountMl});
  final String userId;
  final int amountMl;

  @override
  List<Object?> get props => [userId, amountMl];
}

class AddWaterLogUseCase implements UseCase<WaterLog, AddWaterParams> {
  const AddWaterLogUseCase(this._repository);
  final HealthRepository _repository;

  @override
  Future<Either<Failure, WaterLog>> call(AddWaterParams params) {
    if (params.amountMl <= 0 || params.amountMl > 5000) {
      return Future.value(
        const Left(ValidationFailure('Lượng nước phải từ 1 đến 5000 ml.')),
      );
    }
    return _repository.addWaterLog(
      userId: params.userId,
      amountMl: params.amountMl,
    );
  }
}

class AddSleepParams extends Equatable {
  const AddSleepParams({
    required this.userId,
    required this.durationHours,
    required this.quality,
    required this.bedtime,
    required this.wakeTime,
  });

  final String userId;
  final double durationHours;
  final int quality;
  final DateTime bedtime;
  final DateTime wakeTime;

  @override
  List<Object?> get props =>
      [userId, durationHours, quality, bedtime, wakeTime];
}

class AddSleepLogUseCase implements UseCase<SleepLog, AddSleepParams> {
  const AddSleepLogUseCase(this._repository);
  final HealthRepository _repository;

  @override
  Future<Either<Failure, SleepLog>> call(AddSleepParams params) {
    if (params.durationHours <= 0 || params.durationHours > 24) {
      return Future.value(
        const Left(ValidationFailure('Thời lượng ngủ phải từ 0.5 đến 24 giờ.')),
      );
    }
    return _repository.addSleepLog(
      userId: params.userId,
      durationHours: params.durationHours,
      quality: params.quality.clamp(1, 5),
      bedtime: params.bedtime,
      wakeTime: params.wakeTime,
    );
  }
}

class AddWeightParams extends Equatable {
  const AddWeightParams({
    required this.userId,
    required this.weightKg,
    this.note,
  });

  final String userId;
  final double weightKg;
  final String? note;

  @override
  List<Object?> get props => [userId, weightKg, note];
}

class AddWeightLogUseCase implements UseCase<WeightLog, AddWeightParams> {
  const AddWeightLogUseCase(this._repository);
  final HealthRepository _repository;

  @override
  Future<Either<Failure, WeightLog>> call(AddWeightParams params) {
    if (params.weightKg < 20 || params.weightKg > 300) {
      return Future.value(
        const Left(ValidationFailure('Cân nặng phải nằm trong khoảng 20–300 kg.')),
      );
    }
    return _repository.addWeightLog(
      userId: params.userId,
      weightKg: params.weightKg,
      note: params.note,
    );
  }
}

class AddWorkoutParams extends Equatable {
  const AddWorkoutParams({
    required this.userId,
    required this.activityType,
    required this.durationSeconds,
    required this.caloriesBurned,
    this.note,
  });

  final String userId;
  final String activityType;
  final int durationSeconds;
  final int caloriesBurned;
  final String? note;

  @override
  List<Object?> get props =>
      [userId, activityType, durationSeconds, caloriesBurned, note];
}

class AddWorkoutLogUseCase implements UseCase<WorkoutLog, AddWorkoutParams> {
  const AddWorkoutLogUseCase(this._repository);
  final HealthRepository _repository;

  @override
  Future<Either<Failure, WorkoutLog>> call(AddWorkoutParams params) {
    if (params.durationSeconds <= 0) {
      return Future.value(
        const Left(ValidationFailure('Thời gian tập phải lớn hơn 0 giây.')),
      );
    }
    return _repository.addWorkoutLog(
      userId: params.userId,
      activityType: params.activityType,
      durationSeconds: params.durationSeconds,
      caloriesBurned: params.caloriesBurned,
      note: params.note,
    );
  }
}
