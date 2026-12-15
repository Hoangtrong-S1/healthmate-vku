import 'package:equatable/equatable.dart';

enum MealType {
  breakfast('breakfast', 'Bữa sáng'),
  lunch('lunch', 'Bữa trưa'),
  dinner('dinner', 'Bữa tối'),
  snack('snack', 'Bữa phụ');

  const MealType(this.code, this.label);
  final String code;
  final String label;

  static MealType fromCode(String code) {
    return MealType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => MealType.lunch,
    );
  }
}

class NutritionFacts extends Equatable {
  const NutritionFacts({
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.source = 'manual',
    this.barcode,
  });

  final String name;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String source;
  final String? barcode;

  @override
  List<Object?> get props =>
      [name, calories, proteinG, carbsG, fatG, source, barcode];
}

class MealLog extends Equatable {
  const MealLog({
    required this.id,
    required this.userId,
    required this.name,
    required this.mealType,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.source,
    required this.loggedAt,
    this.barcode,
    this.isSynced = false,
  });

  final String id;
  final String userId;
  final String name;
  final MealType mealType;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String source;
  final String? barcode;
  final DateTime loggedAt;
  final bool isSynced;

  @override
  List<Object?> get props => [
        id,
        userId,
        name,
        mealType,
        calories,
        proteinG,
        carbsG,
        fatG,
        source,
        barcode,
        loggedAt,
        isSynced,
      ];
}
