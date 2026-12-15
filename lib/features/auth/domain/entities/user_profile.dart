import 'package:equatable/equatable.dart';

class UserProfile extends Equatable {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.heightCm,
    required this.weightKg,
    required this.targetWeightKg,
    required this.dailyWaterGoalMl,
    required this.dailyCalorieGoal,
    required this.dailySleepGoalHours,
    required this.onboardingCompleted,
    required this.updatedAt,
  });

  final String id;
  final String email;
  final String fullName;
  final double heightCm;
  final double weightKg;
  final double targetWeightKg;
  final int dailyWaterGoalMl;
  final int dailyCalorieGoal;
  final double dailySleepGoalHours;
  final bool onboardingCompleted;
  final DateTime updatedAt;

  /// Body Mass Index (kg / m^2).
  double get bmi {
    final meters = heightCm / 100.0;
    if (meters <= 0) return 0;
    return weightKg / (meters * meters);
  }

  String get bmiCategory {
    final value = bmi;
    if (value < 18.5) return 'Thiếu cân';
    if (value < 25.0) return 'Bình thường';
    if (value < 30.0) return 'Thừa cân';
    return 'Béo phì';
  }

  /// Suggested daily water intake (~35 ml per kg, clamped to 1500–4000 ml).
  static int recommendedWaterMl(double weightKg) {
    final raw = (weightKg * 35).round();
    final rounded = ((raw / 50).round()) * 50;
    return rounded.clamp(1500, 4000);
  }

  /// Suggested daily calorie goal based on current vs target weight.
  static int recommendedCalories(double weightKg, double targetWeightKg) {
    final maintenance = (weightKg * 30).round();
    final diff = targetWeightKg - weightKg;
    if (diff < -1.0) return (maintenance - 300).clamp(1300, 3500);
    if (diff > 1.0) return (maintenance + 250).clamp(1500, 3800);
    return maintenance.clamp(1400, 3500);
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? fullName,
    double? heightCm,
    double? weightKg,
    double? targetWeightKg,
    int? dailyWaterGoalMl,
    int? dailyCalorieGoal,
    double? dailySleepGoalHours,
    bool? onboardingCompleted,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      targetWeightKg: targetWeightKg ?? this.targetWeightKg,
      dailyWaterGoalMl: dailyWaterGoalMl ?? this.dailyWaterGoalMl,
      dailyCalorieGoal: dailyCalorieGoal ?? this.dailyCalorieGoal,
      dailySleepGoalHours: dailySleepGoalHours ?? this.dailySleepGoalHours,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        email,
        fullName,
        heightCm,
        weightKg,
        targetWeightKg,
        dailyWaterGoalMl,
        dailyCalorieGoal,
        dailySleepGoalHours,
        onboardingCompleted,
        updatedAt,
      ];
}
