import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late HealthRepositoryImpl repository;
  const userId = 'test-user-01';

  setUp(() async {
    db = await AppDatabase.inMemory(factory: databaseFactoryFfi);
    repository = HealthRepositoryImpl(
      localDataSource: HealthLocalDataSource(db),
      uuid: const Uuid(),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('Logging water, sleep, weight, and workout updates daily summary & sync queue',
      () async {
    await AddWaterLogUseCase(repository)(
      const AddWaterParams(userId: userId, amountMl: 300),
    );
    await AddWaterLogUseCase(repository)(
      const AddWaterParams(userId: userId, amountMl: 500),
    );
    await AddSleepLogUseCase(repository)(
      AddSleepParams(
        userId: userId,
        durationHours: 7.5,
        quality: 4,
        bedtime: DateTime.now().subtract(const Duration(hours: 8)),
        wakeTime: DateTime.now(),
      ),
    );
    await AddWeightLogUseCase(repository)(
      const AddWeightParams(userId: userId, weightKg: 64.5),
    );
    await AddWorkoutLogUseCase(repository)(
      const AddWorkoutParams(
        userId: userId,
        activityType: 'Chạy bộ',
        durationSeconds: 1800,
        caloriesBurned: 276,
      ),
    );

    final summaryRes = await GetDailyHealthSummaryUseCase(repository)(
      DailySummaryParams(userId: userId, date: DateTime.now()),
    );
    expect(summaryRes.isRight(), isTrue);
    final summary = summaryRes.getOrElse(() => throw StateError('missing'));

    expect(summary.waterMl, 800);
    expect(summary.sleepHours, 7.5);
    expect(summary.latestWeightKg, 64.5);
    expect(summary.workoutMinutes, 30);
    expect(summary.caloriesBurned, 276);
    expect(summary.pendingSyncCount, 5);
  });

  test('WorkoutLog MET formula estimates calories reasonably', () {
    final kcal = WorkoutLog.estimateCalories(
      activityType: 'Chạy bộ',
      durationSeconds: 1800, // 30 mins
      weightKg: 65,
    );
    expect(kcal, closeTo(276, 5));
  });

  test('AddWaterLogUseCase rejects out-of-range values', () async {
    final res = await AddWaterLogUseCase(repository)(
      const AddWaterParams(userId: userId, amountMl: -50),
    );
    expect(res.isLeft(), isTrue);
  });
}
