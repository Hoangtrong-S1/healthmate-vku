import 'package:equatable/equatable.dart';

enum BiologicalSex {
  male('male', 'Nam'),
  female('female', 'Nữ');

  const BiologicalSex(this.code, this.label);
  final String code;
  final String label;

  static BiologicalSex fromCode(String? code) =>
      code == 'female' ? BiologicalSex.female : BiologicalSex.male;
}

enum ActivityLevel {
  sedentary('sedentary', 'Ít vận động', 'Ngồi học/văn phòng', 1.2),
  light('light', 'Vận động nhẹ', 'Tập 1–3 buổi/tuần', 1.375),
  moderate('moderate', 'Vận động vừa', 'Tập 3–5 buổi/tuần', 1.55),
  active('active', 'Năng động', 'Tập 6–7 buổi/tuần', 1.725),
  veryActive('very_active', 'Cường độ cao', 'Tập nặng mỗi ngày', 1.9);

  const ActivityLevel(this.code, this.label, this.description, this.multiplier);
  final String code;
  final String label;
  final String description;
  final double multiplier;

  static ActivityLevel fromCode(String? code) {
    return ActivityLevel.values.firstWhere(
      (e) => e.code == code,
      orElse: () => ActivityLevel.light,
    );
  }
}

enum WeightGoalMode {
  loseFast('lose_fast', 'Giảm cân nhanh', -500),
  loseMild('lose_mild', 'Giảm cân nhẹ', -300),
  maintain('maintain', 'Giữ cân', 0),
  gainLean('gain_lean', 'Tăng cơ lành mạnh', 300);

  const WeightGoalMode(this.code, this.label, this.deltaKcal);
  final String code;
  final String label;
  final int deltaKcal;

  static WeightGoalMode fromCode(String? code) {
    return WeightGoalMode.values.firstWhere(
      (e) => e.code == code,
      orElse: () => WeightGoalMode.maintain,
    );
  }
}

enum MacroPreset {
  balanced('balanced', 'Cân bằng (30/40/30)', 0.30, 0.40, 0.30),
  highProtein('high_protein', 'Tăng cơ (35/40/25)', 0.35, 0.40, 0.25),
  lowCarb('low_carb', 'Low-Carb (30/20/50)', 0.30, 0.20, 0.50);

  const MacroPreset(
    this.code,
    this.label,
    this.proteinRatio,
    this.carbsRatio,
    this.fatRatio,
  );
  final String code;
  final String label;
  final double proteinRatio;
  final double carbsRatio;
  final double fatRatio;

  static MacroPreset fromCode(String? code) {
    return MacroPreset.values.firstWhere(
      (e) => e.code == code,
      orElse: () => MacroPreset.balanced,
    );
  }
}

class CaloriePlan extends Equatable {
  const CaloriePlan({
    required this.sex,
    required this.age,
    required this.activityLevel,
    required this.goalMode,
    required this.macroPreset,
    required this.bmr,
    required this.tdee,
    required this.dailyCalorieTarget,
    required this.proteinTargetG,
    required this.carbsTargetG,
    required this.fatTargetG,
    this.includeExerciseCalories = true,
  });

  final BiologicalSex sex;
  final int age;
  final ActivityLevel activityLevel;
  final WeightGoalMode goalMode;
  final MacroPreset macroPreset;
  final int bmr;
  final int tdee;
  final int dailyCalorieTarget;
  final int proteinTargetG;
  final int carbsTargetG;
  final int fatTargetG;
  final bool includeExerciseCalories;

  /// Effective calorie allowance accounting for optional exercise eat-back.
  int effectiveGoal(int burnedCalories) =>
      includeExerciseCalories ? dailyCalorieTarget + burnedCalories : dailyCalorieTarget;

  /// Net calories remaining (negative means over budget).
  int remainingCalories({
    required int consumedCalories,
    required int burnedCalories,
  }) =>
      effectiveGoal(burnedCalories) - consumedCalories;

  /// Recommended per-meal calorie budget (25% / 35% / 30% / 10%).
  int mealBudget(String mealCode) {
    final ratio = switch (mealCode) {
      'breakfast' => 0.25,
      'lunch' => 0.35,
      'dinner' => 0.30,
      _ => 0.10,
    };
    return (dailyCalorieTarget * ratio).round();
  }

  CaloriePlan copyWith({
    BiologicalSex? sex,
    int? age,
    ActivityLevel? activityLevel,
    WeightGoalMode? goalMode,
    MacroPreset? macroPreset,
    int? bmr,
    int? tdee,
    int? dailyCalorieTarget,
    int? proteinTargetG,
    int? carbsTargetG,
    int? fatTargetG,
    bool? includeExerciseCalories,
  }) {
    return CaloriePlan(
      sex: sex ?? this.sex,
      age: age ?? this.age,
      activityLevel: activityLevel ?? this.activityLevel,
      goalMode: goalMode ?? this.goalMode,
      macroPreset: macroPreset ?? this.macroPreset,
      bmr: bmr ?? this.bmr,
      tdee: tdee ?? this.tdee,
      dailyCalorieTarget: dailyCalorieTarget ?? this.dailyCalorieTarget,
      proteinTargetG: proteinTargetG ?? this.proteinTargetG,
      carbsTargetG: carbsTargetG ?? this.carbsTargetG,
      fatTargetG: fatTargetG ?? this.fatTargetG,
      includeExerciseCalories:
          includeExerciseCalories ?? this.includeExerciseCalories,
    );
  }

  Map<String, dynamic> toJson() => {
        'sex': sex.code,
        'age': age,
        'activity': activityLevel.code,
        'goal': goalMode.code,
        'macro': macroPreset.code,
        'bmr': bmr,
        'tdee': tdee,
        'target': dailyCalorieTarget,
        'protein': proteinTargetG,
        'carbs': carbsTargetG,
        'fat': fatTargetG,
        'includeExercise': includeExerciseCalories,
      };

  factory CaloriePlan.fromJson(Map<String, dynamic> json) {
    return CaloriePlan(
      sex: BiologicalSex.fromCode(json['sex'] as String?),
      age: (json['age'] as num?)?.toInt() ?? 21,
      activityLevel: ActivityLevel.fromCode(json['activity'] as String?),
      goalMode: WeightGoalMode.fromCode(json['goal'] as String?),
      macroPreset: MacroPreset.fromCode(json['macro'] as String?),
      bmr: (json['bmr'] as num?)?.toInt() ?? 1600,
      tdee: (json['tdee'] as num?)?.toInt() ?? 2200,
      dailyCalorieTarget: (json['target'] as num?)?.toInt() ?? 2000,
      proteinTargetG: (json['protein'] as num?)?.toInt() ?? 150,
      carbsTargetG: (json['carbs'] as num?)?.toInt() ?? 200,
      fatTargetG: (json['fat'] as num?)?.toInt() ?? 67,
      includeExerciseCalories: json['includeExercise'] as bool? ?? true,
    );
  }

  @override
  List<Object?> get props => [
        sex,
        age,
        activityLevel,
        goalMode,
        macroPreset,
        bmr,
        tdee,
        dailyCalorieTarget,
        proteinTargetG,
        carbsTargetG,
        fatTargetG,
        includeExerciseCalories,
      ];
}

/// Scientific BMR (Mifflin-St Jeor), TDEE, and Macro gram calculator.
class CalorieCalculator {
  const CalorieCalculator._();

  static int calculateBmr({
    required BiologicalSex sex,
    required double weightKg,
    required double heightCm,
    required int age,
  }) {
    final base = (10 * weightKg) + (6.25 * heightCm) - (5 * age);
    final raw = sex == BiologicalSex.male ? base + 5 : base - 161;
    return raw.round().clamp(900, 4000);
  }

  static CaloriePlan calculatePlan({
    required BiologicalSex sex,
    required double weightKg,
    required double heightCm,
    required int age,
    required ActivityLevel activityLevel,
    required WeightGoalMode goalMode,
    required MacroPreset macroPreset,
    bool includeExerciseCalories = true,
  }) {
    final bmr = calculateBmr(
      sex: sex,
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
    );
    final tdee = (bmr * activityLevel.multiplier).round();
    final minSafe = sex == BiologicalSex.female ? 1200 : 1400;
    final target = (tdee + goalMode.deltaKcal).clamp(minSafe, 5000);

    // 1g Protein = 4 kcal, 1g Carbs = 4 kcal, 1g Fat = 9 kcal
    final proteinG = ((target * macroPreset.proteinRatio) / 4).round();
    final carbsG = ((target * macroPreset.carbsRatio) / 4).round();
    final fatG = ((target * macroPreset.fatRatio) / 9).round();

    return CaloriePlan(
      sex: sex,
      age: age,
      activityLevel: activityLevel,
      goalMode: goalMode,
      macroPreset: macroPreset,
      bmr: bmr,
      tdee: tdee,
      dailyCalorieTarget: target,
      proteinTargetG: proteinG,
      carbsTargetG: carbsG,
      fatTargetG: fatG,
      includeExerciseCalories: includeExerciseCalories,
    );
  }
}
