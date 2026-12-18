import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/calorie_calculator.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NutritionCubit extends Cubit<NutritionState> {
  NutritionCubit({
    required NutritionRepository repository,
    required MlKitFoodScannerService scanner,
    AiFoodPhotoService? photoAnalyzer,
    SharedPreferences? prefs,
  })  : _repository = repository,
        _scanner = scanner,
        _photoAnalyzer = photoAnalyzer,
        _prefs = prefs,
        super(NutritionState.initial());

  static const _planKeyPrefix = 'healthmate_calorie_plan_';

  final NutritionRepository _repository;
  final MlKitFoodScannerService _scanner;
  final AiFoodPhotoService? _photoAnalyzer;
  final SharedPreferences? _prefs;

  CaloriePlan _loadSavedPlan(String userId, {UserProfile? profile}) {
    final raw = _prefs?.getString('$_planKeyPrefix$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        return CaloriePlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    return CalorieCalculator.calculatePlan(
      sex: BiologicalSex.male,
      weightKg: profile?.weightKg ?? 65,
      heightCm: profile?.heightCm ?? 170,
      age: 21,
      activityLevel: ActivityLevel.light,
      goalMode: WeightGoalMode.maintain,
      macroPreset: MacroPreset.balanced,
    );
  }

  Future<void> _savePlan(String userId, CaloriePlan plan) async {
    await _prefs?.setString(
      '$_planKeyPrefix$userId',
      jsonEncode(plan.toJson()),
    );
  }

  Future<void> loadForDate({
    required String userId,
    DateTime? date,
    UserProfile? profile,
  }) async {
    final targetDate = AppDateUtils.startOfDay(date ?? state.selectedDate);
    final plan = _loadSavedPlan(userId, profile: profile);
    emit(
      state.copyWith(
        selectedDate: targetDate,
        caloriePlan: plan,
        isLoading: true,
        clearMessage: true,
      ),
    );

    final mealsRes =
        await _repository.getMealsForDate(userId: userId, date: targetDate);
    final burnedRes = await _repository.getBurnedCaloriesForDate(
      userId: userId,
      date: targetDate,
    );
    final trendRes = await _repository.getCalorieTrend(
      userId: userId,
      anchor: targetDate,
      days: 7,
    );
    final recentRes = await _repository.getRecentFoods(userId);
    if (isClosed) return;

    mealsRes.fold(
      (f) => emit(state.copyWith(isLoading: false, message: f.message)),
      (meals) => emit(
        state.copyWith(
          isLoading: false,
          meals: meals,
          burnedCalories: burnedRes.getOrElse(() => 0),
          calorieTrend: trendRes.getOrElse(() => const []),
          recentFoods: recentRes.getOrElse(() => const []),
        ),
      ),
    );
  }

  Future<void> loadTodayMeals(String userId, {UserProfile? profile}) =>
      loadForDate(userId: userId, date: DateTime.now(), profile: profile);

  Future<void> shiftDate(String userId, int deltaDays) async {
    final cur = state.selectedDate;
    final next = DateTime(cur.year, cur.month, cur.day + deltaDays);
    final today = AppDateUtils.startOfDay(DateTime.now());
    if (next.isAfter(today)) return;
    await loadForDate(userId: userId, date: next);
  }

  Future<void> updateCaloriePlan({
    required String userId,
    required CaloriePlan plan,
  }) async {
    await _savePlan(userId, plan);
    emit(
      state.copyWith(
        caloriePlan: plan,
        message:
            'Đã cập nhật mục tiêu ${plan.dailyCalorieTarget} kcal/ngày (BMR ${plan.bmr} · TDEE ${plan.tdee})',
      ),
    );
  }

  Future<void> toggleIncludeExercise({
    required String userId,
    required bool include,
  }) async {
    final updated = state.caloriePlan.copyWith(includeExerciseCalories: include);
    await _savePlan(userId, updated);
    emit(state.copyWith(caloriePlan: updated, clearMessage: true));
  }

  Future<void> addMeal({
    required String userId,
    required MealType mealType,
    required NutritionFacts facts,
  }) async {
    final now = DateTime.now();
    final d = state.selectedDate;
    final timestamp = DateTime(d.year, d.month, d.day, now.hour, now.minute);

    final res = await _repository.addMeal(
      userId: userId,
      mealType: mealType,
      facts: facts,
      loggedAt: timestamp,
    );
    await res.fold(
      (f) async => emit(state.copyWith(message: f.message)),
      (_) async {
        emit(
          state.copyWith(
            clearDraft: true,
            message: 'Đã thêm "${facts.name}" (${facts.calories} kcal)',
          ),
        );
        await loadForDate(userId: userId, date: state.selectedDate);
      },
    );
  }

  Future<void> deleteMeal({
    required String userId,
    required String mealId,
  }) async {
    await _repository.deleteMeal(mealId);
    await loadForDate(userId: userId, date: state.selectedDate);
  }

  Future<void> scanBarcode({ImageSource source = ImageSource.camera}) async {
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final code = await _scanner.scanBarcodeFromImage(source: source);
      if (code == null) {
        emit(
          state.copyWith(
            isScanning: false,
            message: 'Không phát hiện mã vạch trong ảnh.',
          ),
        );
        return;
      }
      final res = await _repository.lookupBarcode(code);
      res.fold(
        (f) => emit(state.copyWith(isScanning: false, message: f.message)),
        (facts) => emit(
          state.copyWith(
            isScanning: false,
            scannedDraft: facts,
            message: 'Đã nhận diện mã vạch $code',
          ),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isScanning: false,
          message: 'Lỗi quét mã vạch ML Kit: $e',
        ),
      );
    }
  }

  Future<void> scanLabelOcr({ImageSource source = ImageSource.camera}) async {
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final facts = await _scanner.scanNutritionLabel(source: source);
      if (facts == null) {
        emit(
          state.copyWith(
            isScanning: false,
            message: 'Không đọc được thông số dinh dưỡng từ ảnh nhãn.',
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          isScanning: false,
          scannedDraft: facts,
          message: 'OCR thành công: ${facts.calories} kcal',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isScanning: false,
          message: 'Lỗi quét OCR ML Kit: $e',
        ),
      );
    }
  }

  Future<void> analyzeFoodPhoto({
    ImageSource source = ImageSource.camera,
  }) async {
    final analyzer = _photoAnalyzer;
    if (analyzer == null) {
      emit(state.copyWith(message: 'Dịch vụ phân tích ảnh AI chưa sẵn sàng.'));
      return;
    }
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final result = await analyzer.captureAndAnalyze(source: source);
      if (result == null) {
        emit(state.copyWith(isScanning: false));
        return;
      }
      if (result.isNotFood) {
        emit(
          state.copyWith(
            isScanning: false,
            clearDraft: true,
            message: result.note ??
                'Ảnh này không phải thực phẩm hay đồ uống. Hãy chụp rõ món ăn hơn nhé!',
          ),
        );
        return;
      }
      final providerTag = result.provider == 'gemini_vision'
          ? 'Cloud Vision'
          : (result.provider == 'mlkit_ocr' ? 'ML Kit OCR' : 'Offline Ước tính');
      final itemsHint = result.items.length > 1
          ? '\nGồm: ${result.items.map((e) => '${e.name} (${e.calories} kcal)').join(', ')}'
          : '';
      emit(
        state.copyWith(
          isScanning: false,
          scannedDraft: result.facts,
          message:
              '[$providerTag] ${result.facts.name} · ~${result.facts.calories} kcal$itemsHint${result.note != null ? "\n${result.note}" : ""}',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isScanning: false,
          message: 'Lỗi phân tích ảnh món ăn: $e',
        ),
      );
    }
  }

  void clearDraft() => emit(state.copyWith(clearDraft: true));
}
