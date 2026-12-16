import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:uuid/uuid.dart';

class NutritionRepositoryImpl implements NutritionRepository {
  const NutritionRepositoryImpl({
    required NutritionLocalDataSource localDataSource,
    required OpenFoodFactsDataSource openFoodFacts,
    required Uuid uuid,
  })  : _local = localDataSource,
        _openFoodFacts = openFoodFacts,
        _uuid = uuid;

  final NutritionLocalDataSource _local;
  final OpenFoodFactsDataSource _openFoodFacts;
  final Uuid _uuid;

  @override
  Future<Either<Failure, List<MealLog>>> getMealsForDate({
    required String userId,
    required DateTime date,
  }) async {
    try {
      return Right(await _local.getMealsForDate(userId: userId, date: date));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải nhật ký bữa ăn: $e'));
    }
  }

  @override
  Future<Either<Failure, MealLog>> addMeal({
    required String userId,
    required MealType mealType,
    required NutritionFacts facts,
    DateTime? loggedAt,
  }) async {
    if (facts.name.trim().isEmpty || facts.calories < 0) {
      return const Left(
        ValidationFailure('Tên món ăn và lượng calo không hợp lệ.'),
      );
    }
    try {
      final meal = MealLog(
        id: _uuid.v4(),
        userId: userId,
        name: facts.name.trim(),
        mealType: mealType,
        calories: facts.calories,
        proteinG: facts.proteinG,
        carbsG: facts.carbsG,
        fatG: facts.fatG,
        source: facts.source,
        barcode: facts.barcode,
        loggedAt: loggedAt ?? DateTime.now(),
      );
      await _local.insertMeal(meal);
      return Right(meal);
    } catch (e) {
      return Left(DatabaseFailure('Không thể lưu bữa ăn: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteMeal(String mealId) async {
    try {
      await _local.softDeleteMeal(mealId);
      return const Right(unit);
    } catch (e) {
      return Left(DatabaseFailure('Không thể xóa bữa ăn: $e'));
    }
  }

  @override
  Future<Either<Failure, NutritionFacts>> lookupBarcode(String barcode) async {
    try {
      final found = await _openFoodFacts.fetchByBarcode(barcode);
      if (found == null) {
        return const Left(
          NetworkFailure('Không tìm thấy mã vạch trên Open Food Facts.'),
        );
      }
      return Right(found);
    } catch (e) {
      return Left(NetworkFailure('Lỗi tra cứu mã vạch: $e'));
    }
  }

  @override
  Future<Either<Failure, List<DailyTrendPoint>>> getCalorieTrend({
    required String userId,
    DateTime? anchor,
    int days = 7,
  }) async {
    try {
      return Right(
        await _local.getCalorieTrend(userId: userId, anchor: anchor, days: days),
      );
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải biểu đồ calo 7 ngày: $e'));
    }
  }

  @override
  Future<Either<Failure, int>> getBurnedCaloriesForDate({
    required String userId,
    required DateTime date,
  }) async {
    try {
      return Right(
        await _local.getBurnedCaloriesForDate(userId: userId, date: date),
      );
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải calo đốt từ tập luyện: $e'));
    }
  }

  @override
  Future<Either<Failure, List<NutritionFacts>>> getRecentFoods(
    String userId,
  ) async {
    try {
      return Right(await _local.getRecentUniqueFoods(userId));
    } catch (e) {
      return Left(DatabaseFailure('Không thể tải danh sách món gần đây: $e'));
    }
  }
}
