import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/calorie_calculator.dart';

class NutritionState extends Equatable {
  const NutritionState({
    required this.selectedDate,
    required this.caloriePlan,
    this.isLoading = false,
    this.isScanning = false,
    this.meals = const [],
    this.burnedCalories = 0,
    this.calorieTrend = const [],
    this.recentFoods = const [],
    this.scannedDraft,
    this.message,
  });

  factory NutritionState.initial() {
    final now = DateTime.now();
    return NutritionState(
      selectedDate: DateTime(now.year, now.month, now.day),
      caloriePlan: CalorieCalculator.calculatePlan(
        sex: BiologicalSex.male,
        weightKg: 65,
        heightCm: 170,
        age: 21,
        activityLevel: ActivityLevel.light,
        goalMode: WeightGoalMode.maintain,
        macroPreset: MacroPreset.balanced,
      ),
    );
  }

  final DateTime selectedDate;
  final CaloriePlan caloriePlan;
  final bool isLoading;
  final bool isScanning;
  final List<MealLog> meals;
  final int burnedCalories;
  final List<DailyTrendPoint> calorieTrend;
  final List<NutritionFacts> recentFoods;
  final NutritionFacts? scannedDraft;
  final String? message;

  int get totalCalories => meals.fold(0, (s, m) => s + m.calories);
  double get totalProtein => meals.fold(0.0, (s, m) => s + m.proteinG);
  double get totalCarbs => meals.fold(0.0, (s, m) => s + m.carbsG);
  double get totalFat => meals.fold(0.0, (s, m) => s + m.fatG);

  int get effectiveGoal => caloriePlan.effectiveGoal(burnedCalories);
  int get remainingCalories => caloriePlan.remainingCalories(
        consumedCalories: totalCalories,
        burnedCalories: burnedCalories,
      );

  List<MealLog> mealsOfType(MealType type) =>
      meals.where((m) => m.mealType == type).toList();

  int caloriesOfType(MealType type) =>
      mealsOfType(type).fold(0, (s, m) => s + m.calories);

  NutritionState copyWith({
    DateTime? selectedDate,
    CaloriePlan? caloriePlan,
    bool? isLoading,
    bool? isScanning,
    List<MealLog>? meals,
    int? burnedCalories,
    List<DailyTrendPoint>? calorieTrend,
    List<NutritionFacts>? recentFoods,
    NutritionFacts? scannedDraft,
    bool clearDraft = false,
    String? message,
    bool clearMessage = false,
  }) {
    return NutritionState(
      selectedDate: selectedDate ?? this.selectedDate,
      caloriePlan: caloriePlan ?? this.caloriePlan,
      isLoading: isLoading ?? this.isLoading,
      isScanning: isScanning ?? this.isScanning,
      meals: meals ?? this.meals,
      burnedCalories: burnedCalories ?? this.burnedCalories,
      calorieTrend: calorieTrend ?? this.calorieTrend,
      recentFoods: recentFoods ?? this.recentFoods,
      scannedDraft: clearDraft ? null : (scannedDraft ?? this.scannedDraft),
      message: clearMessage ? null : (message ?? this.message),
    );
  }

  @override
  List<Object?> get props => [
        selectedDate,
        caloriePlan,
        isLoading,
        isScanning,
        meals,
        burnedCalories,
        calorieTrend,
        recentFoods,
        scannedDraft,
        message,
      ];
}
