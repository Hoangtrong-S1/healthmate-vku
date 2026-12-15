import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

class HealthState extends Equatable {
  const HealthState({
    this.isLoading = false,
    this.summary,
    this.waterTrend = const [],
    this.sleepTrend = const [],
    this.recentWater = const [],
    this.recentSleep = const [],
    this.recentWeights = const [],
    this.recentWorkouts = const [],
    this.errorMessage,
  });

  final bool isLoading;
  final DailyHealthSummary? summary;
  final List<DailyTrendPoint> waterTrend;
  final List<DailyTrendPoint> sleepTrend;
  final List<WaterLog> recentWater;
  final List<SleepLog> recentSleep;
  final List<WeightLog> recentWeights;
  final List<WorkoutLog> recentWorkouts;
  final String? errorMessage;

  HealthState copyWith({
    bool? isLoading,
    DailyHealthSummary? summary,
    List<DailyTrendPoint>? waterTrend,
    List<DailyTrendPoint>? sleepTrend,
    List<WaterLog>? recentWater,
    List<SleepLog>? recentSleep,
    List<WeightLog>? recentWeights,
    List<WorkoutLog>? recentWorkouts,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HealthState(
      isLoading: isLoading ?? this.isLoading,
      summary: summary ?? this.summary,
      waterTrend: waterTrend ?? this.waterTrend,
      sleepTrend: sleepTrend ?? this.sleepTrend,
      recentWater: recentWater ?? this.recentWater,
      recentSleep: recentSleep ?? this.recentSleep,
      recentWeights: recentWeights ?? this.recentWeights,
      recentWorkouts: recentWorkouts ?? this.recentWorkouts,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        summary,
        waterTrend,
        sleepTrend,
        recentWater,
        recentSleep,
        recentWeights,
        recentWorkouts,
        errorMessage,
      ];
}
