import 'package:equatable/equatable.dart';

class CoachMessage extends Equatable {
  const CoachMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.provider = 'on_device',
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final String provider; // 'gemini' | 'on_device'

  @override
  List<Object?> get props => [id, isUser, text, timestamp, provider];
}

class HealthSnapshot extends Equatable {
  const HealthSnapshot({
    required this.fullName,
    required this.bmi,
    required this.waterMl,
    required this.waterGoalMl,
    required this.sleepHours,
    required this.sleepGoalHours,
    required this.caloriesIntake,
    required this.calorieGoal,
    required this.workoutMinutes,
    required this.caloriesBurned,
  });

  final String fullName;
  final double bmi;
  final int waterMl;
  final int waterGoalMl;
  final double sleepHours;
  final double sleepGoalHours;
  final int caloriesIntake;
  final int calorieGoal;
  final int workoutMinutes;
  final int caloriesBurned;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'bmi': double.parse(bmi.toStringAsFixed(1)),
        'waterMl': waterMl,
        'waterGoalMl': waterGoalMl,
        'sleepHours': sleepHours,
        'sleepGoalHours': sleepGoalHours,
        'caloriesIntake': caloriesIntake,
        'calorieGoal': calorieGoal,
        'workoutMinutes': workoutMinutes,
        'caloriesBurned': caloriesBurned,
      };

  @override
  List<Object?> get props => [
        fullName,
        bmi,
        waterMl,
        waterGoalMl,
        sleepHours,
        sleepGoalHours,
        caloriesIntake,
        calorieGoal,
        workoutMinutes,
        caloriesBurned,
      ];
}
