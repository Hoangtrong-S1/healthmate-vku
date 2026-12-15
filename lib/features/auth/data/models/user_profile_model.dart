import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';

class UserProfileModel extends UserProfile {
  const UserProfileModel({
    required super.id,
    required super.email,
    required super.fullName,
    required super.heightCm,
    required super.weightKg,
    required super.targetWeightKg,
    required super.dailyWaterGoalMl,
    required super.dailyCalorieGoal,
    required super.dailySleepGoalHours,
    required super.onboardingCompleted,
    required super.updatedAt,
  });

  factory UserProfileModel.fromEntity(UserProfile entity) {
    return UserProfileModel(
      id: entity.id,
      email: entity.email,
      fullName: entity.fullName,
      heightCm: entity.heightCm,
      weightKg: entity.weightKg,
      targetWeightKg: entity.targetWeightKg,
      dailyWaterGoalMl: entity.dailyWaterGoalMl,
      dailyCalorieGoal: entity.dailyCalorieGoal,
      dailySleepGoalHours: entity.dailySleepGoalHours,
      onboardingCompleted: entity.onboardingCompleted,
      updatedAt: entity.updatedAt,
    );
  }

  factory UserProfileModel.fromDbMap(Map<String, Object?> map) {
    return UserProfileModel(
      id: map['id']! as String,
      email: map['email']! as String,
      fullName: map['full_name']! as String,
      heightCm: (map['height_cm']! as num).toDouble(),
      weightKg: (map['weight_kg']! as num).toDouble(),
      targetWeightKg: (map['target_weight_kg']! as num).toDouble(),
      dailyWaterGoalMl: (map['daily_water_goal_ml']! as num).toInt(),
      dailyCalorieGoal: (map['daily_calorie_goal']! as num).toInt(),
      dailySleepGoalHours: (map['daily_sleep_goal_hours']! as num).toDouble(),
      onboardingCompleted: (map['onboarding_completed']! as num).toInt() == 1,
      updatedAt: DateTime.parse(map['updated_at']! as String),
    );
  }

  factory UserProfileModel.fromSupabaseMap(Map<String, dynamic> map) {
    return UserProfileModel(
      id: map['id'] as String,
      email: map['email'] as String? ?? '',
      fullName: map['full_name'] as String? ?? 'HealthMate User',
      heightCm: (map['height_cm'] as num?)?.toDouble() ?? 170,
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 65,
      targetWeightKg: (map['target_weight_kg'] as num?)?.toDouble() ?? 63,
      dailyWaterGoalMl: (map['daily_water_goal_ml'] as num?)?.toInt() ?? 2200,
      dailyCalorieGoal: (map['daily_calorie_goal'] as num?)?.toInt() ?? 2000,
      dailySleepGoalHours:
          (map['daily_sleep_goal_hours'] as num?)?.toDouble() ?? 7.5,
      onboardingCompleted: map['onboarding_completed'] as bool? ?? false,
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : DateTime.now(),
    );
  }

  Map<String, Object?> toDbMap() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'target_weight_kg': targetWeightKg,
      'daily_water_goal_ml': dailyWaterGoalMl,
      'daily_calorie_goal': dailyCalorieGoal,
      'daily_sleep_goal_hours': dailySleepGoalHours,
      'onboarding_completed': onboardingCompleted ? 1 : 0,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toSupabaseMap() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'target_weight_kg': targetWeightKg,
      'daily_water_goal_ml': dailyWaterGoalMl,
      'daily_calorie_goal': dailyCalorieGoal,
      'daily_sleep_goal_hours': dailySleepGoalHours,
      'onboarding_completed': onboardingCompleted,
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
