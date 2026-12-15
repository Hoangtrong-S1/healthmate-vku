import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

class NutritionState extends Equatable {
  const NutritionState({
    this.isLoading = false,
    this.isScanning = false,
    this.meals = const [],
    this.scannedDraft,
    this.message,
  });

  final bool isLoading;
  final bool isScanning;
  final List<MealLog> meals;
  final NutritionFacts? scannedDraft;
  final String? message;

  int get totalCalories => meals.fold(0, (s, m) => s + m.calories);
  double get totalProtein => meals.fold(0.0, (s, m) => s + m.proteinG);
  double get totalCarbs => meals.fold(0.0, (s, m) => s + m.carbsG);
  double get totalFat => meals.fold(0.0, (s, m) => s + m.fatG);

  NutritionState copyWith({
    bool? isLoading,
    bool? isScanning,
    List<MealLog>? meals,
    NutritionFacts? scannedDraft,
    bool clearDraft = false,
    String? message,
    bool clearMessage = false,
  }) {
    return NutritionState(
      isLoading: isLoading ?? this.isLoading,
      isScanning: isScanning ?? this.isScanning,
      meals: meals ?? this.meals,
      scannedDraft: clearDraft ? null : (scannedDraft ?? this.scannedDraft),
      message: clearMessage ? null : (message ?? this.message),
    );
  }

  @override
  List<Object?> get props => [isLoading, isScanning, meals, scannedDraft, message];
}
