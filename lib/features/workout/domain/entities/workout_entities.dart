import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

enum SetType {
  normal('N', 'Chính'),
  warmup('W', 'Khởi động'),
  dropset('D', 'Drop-set'),
  failure('F', 'Tới ngưỡng');

  const SetType(this.code, this.label);
  final String code;
  final String label;

  SetType get next {
    final values = SetType.values;
    return values[(index + 1) % values.length];
  }

  static SetType fromCode(String? code) {
    return SetType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => SetType.normal,
    );
  }
}

class ExerciseItem extends Equatable {
  const ExerciseItem({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.description,
    this.equipment = 'Cơ thể',
    this.secondaryMuscles = '',
    this.steps = const [],
    this.commonMistake = '',
    this.defaultSets = 3,
    this.defaultReps = 10,
    this.defaultWeightKg = 0,
    this.defaultDurationSeconds = 40,
    this.metValue = 5.5,
  });

  final String id;
  final String name;
  final String muscleGroup;
  final String description;
  final String equipment;
  final String secondaryMuscles;
  final List<String> steps;
  final String commonMistake;
  final int defaultSets;
  final int defaultReps;
  final double defaultWeightKg;
  final int defaultDurationSeconds;
  final double metValue;

  @override
  List<Object?> get props => [
        id,
        name,
        muscleGroup,
        description,
        equipment,
        secondaryMuscles,
        steps,
        commonMistake,
        defaultSets,
        defaultReps,
        defaultWeightKg,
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
    this.setType = SetType.normal,
  });

  final int setNumber;
  final int reps;
  final double weightKg;
  final bool completed;
  final SetType setType;

  /// Total tonnage for this set (kg * reps).
  double get volume => completed ? (weightKg * reps) : 0;

  /// Epley 1RM formula: 1RM = weight * (1 + reps / 30).
  double get estimated1RM {
    if (weightKg <= 0 || reps <= 0) return 0;
    if (reps == 1) return weightKg;
    return weightKg * (1 + reps / 30.0);
  }

  String get compactLabel => weightKg > 0
      ? '${weightKg == weightKg.roundToDouble() ? weightKg.round() : weightKg}kg × $reps'
      : '$reps lần';

  ExerciseSetEntry copyWith({
    int? setNumber,
    int? reps,
    double? weightKg,
    bool? completed,
    SetType? setType,
  }) {
    return ExerciseSetEntry(
      setNumber: setNumber ?? this.setNumber,
      reps: reps ?? this.reps,
      weightKg: weightKg ?? this.weightKg,
      completed: completed ?? this.completed,
      setType: setType ?? this.setType,
    );
  }

  Map<String, dynamic> toJson() => {
        'set': setNumber,
        'reps': reps,
        'kg': weightKg,
        'done': completed,
        'type': setType.code,
      };

  factory ExerciseSetEntry.fromJson(Map<String, dynamic> json) {
    return ExerciseSetEntry(
      setNumber: (json['set'] as num?)?.toInt() ?? 1,
      reps: (json['reps'] as num?)?.toInt() ?? 10,
      weightKg: (json['kg'] as num?)?.toDouble() ?? 0,
      completed: json['done'] as bool? ?? true,
      setType: SetType.fromCode(json['type'] as String?),
    );
  }

  @override
  List<Object?> get props => [setNumber, reps, weightKg, completed, setType];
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

  double get totalVolume => sets.fold(0.0, (s, e) => s + e.volume);

  double get maxWeightKg => sets
      .where((s) => s.completed)
      .fold(0.0, (best, s) => s.weightKg > best ? s.weightKg : best);

  double get best1RM => sets
      .where((s) => s.completed)
      .fold(0.0, (best, s) => s.estimated1RM > best ? s.estimated1RM : best);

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

class GymTemplate extends Equatable {
  const GymTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.splitTag,
    required this.exerciseIds,
    this.isCustom = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String splitTag;
  final List<String> exerciseIds;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'splitTag': splitTag,
        'exerciseIds': exerciseIds,
        'isCustom': isCustom,
      };

  factory GymTemplate.fromJson(Map<String, dynamic> json) {
    return GymTemplate(
      id: json['id'] as String? ?? 'custom',
      title: json['title'] as String? ?? 'Buổi tập Gym',
      subtitle: json['subtitle'] as String? ?? '',
      splitTag: json['splitTag'] as String? ?? 'Tự tạo',
      exerciseIds: ((json['exerciseIds'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      isCustom: json['isCustom'] as bool? ?? true,
    );
  }

  @override
  List<Object?> get props =>
      [id, title, subtitle, splitTag, exerciseIds, isCustom];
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

/// Structured session metadata encoded into `workout_logs.note` JSON.
class WorkoutSessionMeta extends Equatable {
  static const List<String> historyFilterLabels = [
    'Tất cả',
    'Gym',
    'Cardio',
    'HIIT',
  ];

  static bool matchesHistoryFilter(WorkoutLog log, String filter) {
    if (filter == 'Tất cả') return true;
    final meta = tryParse(log.note);
    final isGym = log.activityType == 'Gym' ||
        meta?.mode == 'gym' ||
        meta?.mode == 'sets';
    final isHiit = log.activityType == 'HIIT' || meta?.mode == 'interval';
    return switch (filter) {
      'Gym' => isGym,
      'HIIT' => isHiit,
      'Cardio' => !isGym && !isHiit,
      _ => log.activityType == filter,
    };
  }

  const WorkoutSessionMeta({
    required this.mode,
    required this.rpe,
    this.routineTitle,
    this.userNote,
    this.roundsCompleted,
    this.prBadges = const [],
    this.exercises = const [],
  });

  final String mode; // 'timer' | 'interval' | 'sets' | 'gym' | 'routine'
  final int rpe; // 1..5
  final String? routineTitle;
  final String? userNote;
  final int? roundsCompleted;
  final List<String> prBadges;
  final List<LoggedExerciseDetail> exercises;

  double get totalVolume => exercises.fold(0.0, (s, e) => s + e.totalVolume);

  int get totalCompletedSets =>
      exercises.fold(0, (s, e) => s + e.completedSets);

  String get modeLabel => switch (mode) {
        'interval' => 'HIIT / Tabata',
        'sets' || 'gym' => 'Gym Pro',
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
        'v': 2,
        'mode': mode,
        'rpe': rpe,
        if (routineTitle != null && routineTitle!.isNotEmpty)
          'routine': routineTitle,
        if (userNote != null && userNote!.trim().isNotEmpty)
          'note': userNote!.trim(),
        if (roundsCompleted != null) 'rounds': roundsCompleted,
        if (prBadges.isNotEmpty) 'prs': prBadges,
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
      final rawPrs = (map['prs'] as List<dynamic>?) ?? const [];
      return WorkoutSessionMeta(
        mode: map['mode'] as String? ?? 'timer',
        rpe: ((map['rpe'] as num?)?.toInt() ?? 3).clamp(1, 5),
        routineTitle: map['routine'] as String?,
        userNote: map['note'] as String?,
        roundsCompleted: (map['rounds'] as num?)?.toInt(),
        prBadges: rawPrs.map((e) => e.toString()).toList(),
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
  List<Object?> get props => [
        mode,
        rpe,
        routineTitle,
        userNote,
        roundsCompleted,
        prBadges,
        exercises,
      ];
}

class ExerciseProgressPoint extends Equatable {
  const ExerciseProgressPoint({
    required this.date,
    required this.maxWeightKg,
    required this.estimated1RM,
    required this.volumeKg,
  });

  final DateTime date;
  final double maxWeightKg;
  final double estimated1RM;
  final double volumeKg;

  @override
  List<Object?> get props => [date, maxWeightKg, estimated1RM, volumeKg];
}

class ExercisePersonalRecord extends Equatable {
  const ExercisePersonalRecord({
    required this.exerciseName,
    required this.muscleGroup,
    required this.bestWeightKg,
    required this.best1RM,
    required this.bestVolumeKg,
    required this.achievedAt,
  });

  final String exerciseName;
  final String muscleGroup;
  final double bestWeightKg;
  final double best1RM;
  final double bestVolumeKg;
  final DateTime achievedAt;

  @override
  List<Object?> get props => [
        exerciseName,
        muscleGroup,
        bestWeightKg,
        best1RM,
        bestVolumeKg,
        achievedAt,
      ];
}

/// Pure domain analytics for Progressive Overload, Personal Records (PR),
/// 1RM progression curves, and Weekly Muscle Group Balance.
class GymAnalyticsEngine {
  const GymAnalyticsEngine._();

  /// Returns completed sets from the most recent logged session of [exerciseName].
  static List<ExerciseSetEntry> lastSessionSets(
    String exerciseName,
    List<WorkoutLog> history,
  ) {
    final sorted = List<WorkoutLog>.from(history)
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));

    for (final w in sorted) {
      final meta = WorkoutSessionMeta.tryParse(w.note);
      if (meta == null) continue;
      for (final ex in meta.exercises) {
        if (ex.exerciseName == exerciseName && ex.completedSets > 0) {
          return ex.sets.where((s) => s.completed).toList();
        }
      }
    }
    return const [];
  }

  /// Detects new Personal Records achieved in [newExercises] compared to [history].
  static List<String> detectNewPrBadges(
    List<LoggedExerciseDetail> newExercises,
    List<WorkoutLog> history,
  ) {
    final historicalBestWeight = <String, double>{};
    final historicalBest1RM = <String, double>{};

    for (final w in history) {
      final meta = WorkoutSessionMeta.tryParse(w.note);
      if (meta == null) continue;
      for (final ex in meta.exercises) {
        final prevW = historicalBestWeight[ex.exerciseName] ?? 0;
        if (ex.maxWeightKg > prevW) {
          historicalBestWeight[ex.exerciseName] = ex.maxWeightKg;
        }
        final prev1RM = historicalBest1RM[ex.exerciseName] ?? 0;
        if (ex.best1RM > prev1RM) {
          historicalBest1RM[ex.exerciseName] = ex.best1RM;
        }
      }
    }

    final badges = <String>[];
    for (final ex in newExercises) {
      if (ex.completedSets == 0 || ex.maxWeightKg <= 0) continue;
      final prevW = historicalBestWeight[ex.exerciseName] ?? 0;
      final prev1RM = historicalBest1RM[ex.exerciseName] ?? 0;
      if (prevW > 0 && ex.maxWeightKg > prevW) {
        badges.add(
          'PR tạ mới: ${ex.exerciseName} (${ex.maxWeightKg.toStringAsFixed(1)} kg)',
        );
      } else if (prev1RM > 0 && ex.best1RM > prev1RM + 0.5) {
        badges.add(
          'PR 1RM: ${ex.exerciseName} (~${ex.best1RM.toStringAsFixed(1)} kg)',
        );
      } else if (prevW == 0 && ex.maxWeightKg > 0) {
        badges.add(
          'Mốc đầu tiên: ${ex.exerciseName} (${ex.maxWeightKg.toStringAsFixed(1)} kg)',
        );
      }
    }
    return badges;
  }

  /// Lists all distinct logged exercise names that have weighted or set history.
  static List<String> loggedExerciseNames(List<WorkoutLog> history) {
    final names = <String>{};
    for (final w in history) {
      final meta = WorkoutSessionMeta.tryParse(w.note);
      if (meta == null) continue;
      for (final ex in meta.exercises) {
        if (ex.completedSets > 0) names.add(ex.exerciseName);
      }
    }
    return names.toList()..sort();
  }

  /// Chronological progression points for a single exercise (oldest -> newest).
  static List<ExerciseProgressPoint> progressionForExercise(
    String exerciseName,
    List<WorkoutLog> history,
  ) {
    final sorted = List<WorkoutLog>.from(history)
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));

    final points = <ExerciseProgressPoint>[];
    for (final w in sorted) {
      final meta = WorkoutSessionMeta.tryParse(w.note);
      if (meta == null) continue;
      for (final ex in meta.exercises) {
        if (ex.exerciseName == exerciseName && ex.completedSets > 0) {
          points.add(
            ExerciseProgressPoint(
              date: w.loggedAt,
              maxWeightKg: ex.maxWeightKg,
              estimated1RM: ex.best1RM,
              volumeKg: ex.totalVolume,
            ),
          );
        }
      }
    }
    return points;
  }

  /// All-time Personal Records sorted by best 1RM descending.
  static List<ExercisePersonalRecord> personalRecords(
    List<WorkoutLog> history,
  ) {
    final map = <String, ExercisePersonalRecord>{};
    for (final w in history) {
      final meta = WorkoutSessionMeta.tryParse(w.note);
      if (meta == null) continue;
      for (final ex in meta.exercises) {
        if (ex.completedSets == 0 || ex.maxWeightKg <= 0) continue;
        final existing = map[ex.exerciseName];
        if (existing == null ||
            ex.best1RM > existing.best1RM ||
            ex.maxWeightKg > existing.bestWeightKg) {
          map[ex.exerciseName] = ExercisePersonalRecord(
            exerciseName: ex.exerciseName,
            muscleGroup: ex.muscleGroup,
            bestWeightKg: existing == null
                ? ex.maxWeightKg
                : (ex.maxWeightKg > existing.bestWeightKg
                    ? ex.maxWeightKg
                    : existing.bestWeightKg),
            best1RM: existing == null
                ? ex.best1RM
                : (ex.best1RM > existing.best1RM ? ex.best1RM : existing.best1RM),
            bestVolumeKg: existing == null
                ? ex.totalVolume
                : (ex.totalVolume > existing.bestVolumeKg
                    ? ex.totalVolume
                    : existing.bestVolumeKg),
            achievedAt: w.loggedAt,
          );
        }
      }
    }
    final list = map.values.toList()
      ..sort((a, b) => b.best1RM.compareTo(a.best1RM));
    return list;
  }

  /// Counts completed sets per muscle group during the current Monday..Sunday week.
  static Map<String, int> weeklyMuscleSets(
    List<WorkoutLog> history, {
    DateTime? anchor,
  }) {
    final now = AppDateUtils.startOfDay(anchor ?? DateTime.now());
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final sundayEnd =
        DateTime(monday.year, monday.month, monday.day + 6, 23, 59, 59, 999);

    final counts = <String, int>{
      'Ngực': 0,
      'Lưng': 0,
      'Vai': 0,
      'Tay trước': 0,
      'Tay sau': 0,
      'Chân & Mông': 0,
      'Bụng / Core': 0,
    };

    for (final w in history) {
      if (w.loggedAt.isBefore(monday) || w.loggedAt.isAfter(sundayEnd)) {
        continue;
      }
      final meta = WorkoutSessionMeta.tryParse(w.note);
      if (meta == null) continue;
      for (final ex in meta.exercises) {
        final key = ex.muscleGroup == 'Chân' ? 'Chân & Mông' : ex.muscleGroup;
        if (counts.containsKey(key)) {
          counts[key] = (counts[key] ?? 0) + ex.completedSets;
        }
      }
    }
    return counts;
  }
}

class WeeklyWorkoutStats extends Equatable {
  const WeeklyWorkoutStats({
    required this.sessionsThisWeek,
    required this.targetSessions,
    required this.minutesThisWeek,
    required this.targetMinutes,
    required this.caloriesThisWeek,
    required this.volumeThisWeekKg,
    required this.streakDays,
    required this.activeWeekdays,
    required this.dailyMinutesTrend,
  });

  final int sessionsThisWeek;
  final int targetSessions;
  final int minutesThisWeek;
  final int targetMinutes;
  final int caloriesThisWeek;
  final double volumeThisWeekKg;
  final int streakDays;
  final Set<int> activeWeekdays;
  final List<DailyTrendPoint> dailyMinutesTrend;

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
    double totalVolume = 0;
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
        final meta = WorkoutSessionMeta.tryParse(w.note);
        if (meta != null) totalVolume += meta.totalVolume;
      }
    }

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
      volumeThisWeekKg: totalVolume,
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
        volumeThisWeekKg,
        streakDays,
        activeWeekdays,
        dailyMinutesTrend,
      ];
}
