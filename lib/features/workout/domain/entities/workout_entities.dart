import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

class ExerciseItem extends Equatable {
  const ExerciseItem({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.description,
    this.defaultSets = 3,
    this.defaultReps = 12,
    this.defaultDurationSeconds = 40,
    this.metValue = 5.5,
  });

  final String id;
  final String name;
  final String muscleGroup;
  final String description;
  final int defaultSets;
  final int defaultReps;
  final int defaultDurationSeconds;
  final double metValue;

  @override
  List<Object?> get props => [
        id,
        name,
        muscleGroup,
        description,
        defaultSets,
        defaultReps,
        defaultDurationSeconds,
        metValue,
      ];
}

class ExerciseSetEntry extends Equatable {
  const ExerciseSetEntry({
    required this.setNumber,
    required this.reps,
    required this.weightKg,
    this.completed = false,
  });

  final int setNumber;
  final int reps;
  final double weightKg;
  final bool completed;

  ExerciseSetEntry copyWith({
    int? setNumber,
    int? reps,
    double? weightKg,
    bool? completed,
  }) {
    return ExerciseSetEntry(
      setNumber: setNumber ?? this.setNumber,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      completed: completed ?? this.completed,
    );
  }

  Map<String, dynamic> toJson() => {
        'set': setNumber,
        'reps': reps,
        'kg': weightKg,
        'done': completed,
      };

  factory ExerciseSetEntry.fromJson(Map<String, dynamic> json) {
    return ExerciseSetEntry(
      setNumber: (json['set'] as num?)?.toInt() ?? 1,
      reps: (json['reps'] as num?)?.toInt() ?? 10,
      weightKg: (json['kg'] as num?)?.toDouble() ?? 0,
      completed: json['done'] as bool? ?? true,
    );
  }

  @override
  List<Object?> get props => [setNumber, reps, weightKg, completed];
}

class LoggedExerciseDetail extends Equatable {
  const LoggedExerciseDetail({
    required this.exerciseName,
    required this.muscleGroup,
    required this.sets,
  });

  final String exerciseName;
  final String muscleGroup;
  final List<ExerciseSetEntry> sets;

  int get completedSets => sets.where((s) => s.completed).length;

  Map<String, dynamic> toJson() => {
        'name': exerciseName,
        'muscle': muscleGroup,
        'sets': sets.map((s) => s.toJson()).toList(),
      };

  factory LoggedExerciseDetail.fromJson(Map<String, dynamic> json) {
    final rawSets = (json['sets'] as List<dynamic>?) ?? const [];
    return LoggedExerciseDetail(
      exerciseName: json['name'] as String? ?? 'Bài tập',
      muscleGroup: json['muscle'] as String? ?? 'Toàn thân',
      sets: rawSets
          .whereType<Map<String, dynamic>>()
          .map(ExerciseSetEntry.fromJson)
          .toList(),
    );
  }

  @override
  List<Object?> get props => [exerciseName, muscleGroup, sets];
}

class GuidedRoutine extends Equatable {
  const GuidedRoutine({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.level,
    required this.estimatedMinutes,
    required this.activityType,
    required this.restBetweenSeconds,
    required this.exercises,
  });

  final String id;
  final String title;
  final String subtitle;
  final String level;
  final int estimatedMinutes;
  final String activityType;
  final int restBetweenSeconds;
  final List<ExerciseItem> exercises;

  @override
  List<Object?> get props => [
        id,
        title,
        subtitle,
        level,
        estimatedMinutes,
        activityType,
        restBetweenSeconds,
        exercises,
      ];
}

class IntervalConfig extends Equatable {
  const IntervalConfig({
    this.workSeconds = 30,
    this.restSeconds = 15,
    this.rounds = 8,
  });

  final int workSeconds;
  final int restSeconds;
  final int rounds;

  int get totalPlannedSeconds =>
      (workSeconds * rounds) + (restSeconds * (rounds - 1).clamp(0, 100));

  IntervalConfig copyWith({
    int? workSeconds,
    int? restSeconds,
    int? rounds,
  }) {
    return IntervalConfig(
      workSeconds: workSeconds ?? this.workSeconds,
      restSeconds: restSeconds ?? this.restSeconds,
      rounds: rounds ?? this.rounds,
    );
  }

  @override
  List<Object?> get props => [workSeconds, restSeconds, rounds];
}

/// Structured session metadata encoded cleanly into `workout_logs.note` JSON
/// so both local SQLite and Supabase sync preserve full workout details.
class WorkoutSessionMeta extends Equatable {
  const WorkoutSessionMeta({
    required this.mode,
    required this.rpe,
    this.routineTitle,
    this.userNote,
    this.roundsCompleted,
    this.exercises = const [],
  });

  final String mode; // 'timer' | 'interval' | 'sets' | 'routine'
  final int rpe; // 1..5
  final String? routineTitle;
  final String? userNote;
  final int? roundsCompleted;
  final List<LoggedExerciseDetail> exercises;

  String get modeLabel => switch (mode) {
        'interval' => 'HIIT / Tabata',
        'sets' => 'Sets & Reps',
        'routine' => 'Gói bài tập',
        _ => 'Tự do',
      };

  String get rpeLabel => switch (rpe) {
        1 => 'Rất nhẹ',
        2 => 'Nhẹ nhàng',
        3 => 'Vừa sức',
        4 => 'Khá nặng',
        _ => 'Tối đa',
      };

  String encode() => jsonEncode({
        'v': 1,
        'mode': mode,
        'rpe': rpe,
        if (routineTitle != null && routineTitle!.isNotEmpty)
          'routine': routineTitle,
        if (userNote != null && userNote!.trim().isNotEmpty)
          'note': userNote!.trim(),
        if (roundsCompleted != null) 'rounds': roundsCompleted,
        if (exercises.isNotEmpty)
          'exercises': exercises.map((e) => e.toJson()).toList(),
      });

  static WorkoutSessionMeta? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    if (!raw.trim().startsWith('{')) {
      return WorkoutSessionMeta(mode: 'timer', rpe: 3, userNote: raw.trim());
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final rawEx = (map['exercises'] as List<dynamic>?) ?? const [];
      return WorkoutSessionMeta(
        mode: map['mode'] as String? ?? 'timer',
        rpe: ((map['rpe'] as num?)?.toInt() ?? 3).clamp(1, 5),
        routineTitle: map['routine'] as String?,
        userNote: map['note'] as String?,
        roundsCompleted: (map['rounds'] as num?)?.toInt(),
        exercises: rawEx
            .whereType<Map<String, dynamic>>()
            .map(LoggedExerciseDetail.fromJson)
            .toList(),
      );
    } catch (_) {
      return WorkoutSessionMeta(mode: 'timer', rpe: 3, userNote: raw.trim());
    }
  }

  @override
  List<Object?> get props =>
      [mode, rpe, routineTitle, userNote, roundsCompleted, exercises];
}

class WeeklyWorkoutStats extends Equatable {
  const WeeklyWorkoutStats({
    required this.sessionsThisWeek,
    required this.targetSessions,
    required this.minutesThisWeek,
    required this.targetMinutes,
    required this.caloriesThisWeek,
    required this.streakDays,
    required this.activeWeekdays,
    required this.dailyMinutesTrend,
  });

  final int sessionsThisWeek;
  final int targetSessions;
  final int minutesThisWeek;
  final int targetMinutes;
  final int caloriesThisWeek;
  final int streakDays;
  final Set<int> activeWeekdays; // DateTime.monday (1) .. DateTime.sunday (7)
  final List<DailyTrendPoint> dailyMinutesTrend;

  /// Pure domain calculator for weekly progress, streak, and 7-day trend chart.
  static WeeklyWorkoutStats fromWorkouts(
    List<WorkoutLog> workouts, {
    DateTime? anchor,
    int targetSessions = 5,
    int targetMinutes = 150,
  }) {
    final now = AppDateUtils.startOfDay(anchor ?? DateTime.now());
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final sundayEnd = DateTime(
      monday.year,
      monday.month,
      monday.day + 6,
      23,
      59,
      59,
      999,
    );

    int sessions = 0;
    int totalSeconds = 0;
    int totalKcal = 0;
    final weekdays = <int>{};
    final activeDayKeys = <String>{};
    final minutesByDayKey = <String, double>{};

    for (final w in workouts) {
      final key = AppDateUtils.dayKey(w.loggedAt);
      activeDayKeys.add(key);
      minutesByDayKey[key] =
          (minutesByDayKey[key] ?? 0) + (w.durationSeconds / 60.0);

      if (!w.loggedAt.isBefore(monday) && !w.loggedAt.isAfter(sundayEnd)) {
        sessions++;
        totalSeconds += w.durationSeconds;
        totalKcal += w.caloriesBurned;
        weekdays.add(w.loggedAt.weekday);
      }
    }

    // Calculate consecutive day streak ending today (or yesterday if today not yet logged)
    int streak = 0;
    var cursor = now;
    if (!activeDayKeys.contains(AppDateUtils.dayKey(cursor))) {
      cursor = DateTime(now.year, now.month, now.day - 1);
    }
    while (activeDayKeys.contains(AppDateUtils.dayKey(cursor))) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    final last7 = AppDateUtils.lastNDays(7, anchor: now);
    final trend = last7
        .map(
          (d) => DailyTrendPoint(
            date: d,
            value: double.parse(
              (minutesByDayKey[AppDateUtils.dayKey(d)] ?? 0).toStringAsFixed(1),
            ),
          ),
        )
        .toList();

    return WeeklyWorkoutStats(
      sessionsThisWeek: sessions,
      targetSessions: targetSessions,
      minutesThisWeek: (totalSeconds / 60).round(),
      targetMinutes: targetMinutes,
      caloriesThisWeek: totalKcal,
      streakDays: streak,
      activeWeekdays: weekdays,
      dailyMinutesTrend: trend,
    );
  }

  @override
  List<Object?> get props => [
        sessionsThisWeek,
        targetSessions,
        minutesThisWeek,
        targetMinutes,
        caloriesThisWeek,
        streakDays,
        activeWeekdays,
        dailyMinutesTrend,
      ];
}
