import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/repositories/health_repository.dart';
import 'package:healthmate_vku/features/health_tracking/domain/services/health_report_exporter.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';

class HealthCubit extends Cubit<HealthState> {
  HealthCubit({
    required HealthRepository repository,
    required GetDailyHealthSummaryUseCase getDailySummary,
    required AddWaterLogUseCase addWaterLog,
    required AddSleepLogUseCase addSleepLog,
    required AddWeightLogUseCase addWeightLog,
    required AddWorkoutLogUseCase addWorkoutLog,
  })  : _repository = repository,
        _getDailySummary = getDailySummary,
        _addWaterLog = addWaterLog,
        _addSleepLog = addSleepLog,
        _addWeightLog = addWeightLog,
        _addWorkoutLog = addWorkoutLog,
        super(const HealthState());

  final HealthRepository _repository;
  final GetDailyHealthSummaryUseCase _getDailySummary;
  final AddWaterLogUseCase _addWaterLog;
  final AddSleepLogUseCase _addSleepLog;
  final AddWeightLogUseCase _addWeightLog;
  final AddWorkoutLogUseCase _addWorkoutLog;

  Future<void> loadDashboard(String userId) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    final today = DateTime.now();

    final summaryRes = await _getDailySummary(
      DailySummaryParams(userId: userId, date: today),
    );
    final waterTrendRes = await _repository.getWaterTrend(userId: userId);
    final sleepTrendRes = await _repository.getSleepTrend(userId: userId);
    final waterLogsRes = await _repository.getRecentWaterLogs(userId);
    final sleepLogsRes = await _repository.getRecentSleepLogs(userId);
    final weightLogsRes = await _repository.getRecentWeightLogs(userId);
    final workoutsRes = await _repository.getRecentWorkouts(userId);
    if (isClosed) return;

    summaryRes.fold(
      (failure) =>
          emit(state.copyWith(isLoading: false, errorMessage: failure.message)),
      (summary) => emit(
        state.copyWith(
          isLoading: false,
          summary: summary,
          waterTrend: waterTrendRes.getOrElse(() => const []),
          sleepTrend: sleepTrendRes.getOrElse(() => const []),
          recentWater: waterLogsRes.getOrElse(() => const []),
          recentSleep: sleepLogsRes.getOrElse(() => const []),
          recentWeights: weightLogsRes.getOrElse(() => const []),
          recentWorkouts: workoutsRes.getOrElse(() => const []),
          clearError: true,
        ),
      ),
    );
  }

  Future<void> logWater({
    required String userId,
    required int amountMl,
  }) async {
    final res = await _addWaterLog(
      AddWaterParams(userId: userId, amountMl: amountMl),
    );
    await res.fold(
      (f) async => emit(state.copyWith(errorMessage: f.message)),
      (_) => loadDashboard(userId),
    );
  }

  Future<void> logSleep({
    required String userId,
    required double durationHours,
    required int quality,
  }) async {
    final wake = DateTime.now();
    final bed = wake.subtract(Duration(minutes: (durationHours * 60).round()));
    final res = await _addSleepLog(
      AddSleepParams(
        userId: userId,
        durationHours: durationHours,
        quality: quality,
        bedtime: bed,
        wakeTime: wake,
      ),
    );
    await res.fold(
      (f) async => emit(state.copyWith(errorMessage: f.message)),
      (_) => loadDashboard(userId),
    );
  }

  Future<void> logWeight({
    required String userId,
    required double weightKg,
    String? note,
  }) async {
    final res = await _addWeightLog(
      AddWeightParams(userId: userId, weightKg: weightKg, note: note),
    );
    await res.fold(
      (f) async => emit(state.copyWith(errorMessage: f.message)),
      (_) => loadDashboard(userId),
    );
  }

  Future<void> logWorkout({
    required String userId,
    required String activityType,
    required int durationSeconds,
    required double userWeightKg,
    String? note,
  }) async {
    final calories = WorkoutLog.estimateCalories(
      activityType: activityType,
      durationSeconds: durationSeconds,
      weightKg: userWeightKg,
    );
    final res = await _addWorkoutLog(
      AddWorkoutParams(
        userId: userId,
        activityType: activityType,
        durationSeconds: durationSeconds,
        caloriesBurned: calories,
        note: note,
      ),
    );
    await res.fold(
      (f) async => emit(state.copyWith(errorMessage: f.message)),
      (_) => loadDashboard(userId),
    );
  }

  /// Tổng hợp báo cáo sức khỏe [days] ngày gần nhất từ SQLite để xuất/sao chép.
  Future<WeeklyHealthReport> buildWeeklyReport(
    UserProfile profile, {
    int days = 7,
    DateTime? anchor,
  }) async {
    final now = DateTime.now();
    final summaries = <DailyHealthSummary>[];
    for (final day in AppDateUtils.lastNDays(days, anchor: anchor ?? now)) {
      final res = await _getDailySummary(
        DailySummaryParams(userId: profile.id, date: day),
      );
      summaries.add(
        res.getOrElse(
          () => DailyHealthSummary(
            date: day,
            waterMl: 0,
            sleepHours: 0,
            caloriesIntake: 0,
            workoutMinutes: 0,
            caloriesBurned: 0,
            latestWeightKg: null,
            pendingSyncCount: 0,
          ),
        ),
      );
    }
    return WeeklyHealthReport(
      profile: profile,
      days: summaries,
      generatedAt: now,
    );
  }

  Future<void> deleteEntry({
    required String userId,
    required String tableName,
    required String recordId,
  }) async {
    await _repository.deleteLog(tableName: tableName, recordId: recordId);
    await loadDashboard(userId);
  }
}
