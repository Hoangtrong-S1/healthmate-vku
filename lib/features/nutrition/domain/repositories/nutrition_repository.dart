import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

abstract class NutritionRepository {
  Future<Either<Failure, List<MealLog>>> getMealsForDate({
    required String userId,
    required DateTime date,
  });

  Future<Either<Failure, MealLog>> addMeal({
    required String userId,
    required MealType mealType,
    required NutritionFacts facts,
    DateTime? loggedAt,
  });

  Future<Either<Failure, Unit>> deleteMeal(String mealId);

  Future<Either<Failure, NutritionFacts>> lookupBarcode(String barcode);

  Future<Either<Failure, List<DailyTrendPoint>>> getCalorieTrend({
    required String userId,
    DateTime? anchor,
    int days = 7,
  });

  Future<Either<Failure, int>> getBurnedCaloriesForDate({
    required String userId,
    required DateTime date,
  });

  Future<Either<Failure, List<NutritionFacts>>> getRecentFoods(String userId);
}
