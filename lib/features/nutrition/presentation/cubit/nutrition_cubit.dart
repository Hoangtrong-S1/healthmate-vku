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

  Future<void> lookupBarcodeCode(String rawCode) async {
    final code = rawCode.replaceAll(RegExp(r'\s+'), '').trim();
    if (code.isEmpty) {
      emit(state.copyWith(message: 'Vui lòng nhập mã vạch sản phẩm.'));
      return;
    }
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final res = await _repository.lookupBarcode(code);
      res.fold(
        (_) => emit(
          state.copyWith(
            isScanning: false,
            scannedDraft: NutritionFacts(
              name: 'Sản phẩm mã $code',
              calories: 0,
              proteinG: 0,
              carbsG: 0,
              fatG: 0,
              source: 'barcode',
              barcode: code,
            ),
            message:
                'Đã đọc mã $code (chưa có trên Open Food Facts) — bạn nhập nhanh Calo từ bao bì nhé!',
          ),
        ),
        (facts) => emit(
          state.copyWith(
            isScanning: false,
            scannedDraft: facts,
            message: 'Đã nhận diện mã vạch $code: ${facts.name}',
          ),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isScanning: false,
          message: 'Lỗi tra cứu mã vạch: $e',
        ),
      );
    }
  }

  Future<void> scanBarcode({ImageSource source = ImageSource.camera}) async {
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final outcome = await _scanner.scanBarcodeOutcome(source: source);
      if (outcome.cancelled) {
        emit(state.copyWith(isScanning: false));
        return;
      }
      final code = outcome.barcode;
      if (code != null && code.isNotEmpty) {
        await lookupBarcodeCode(code);
        return;
      }

      // On Windows/Web (or when ML Kit couldn't read a blurry barcode),
      // use Cloud Vision to read the barcode digits or product directly from the photo.
      final analyzer = _photoAnalyzer;
      if (analyzer != null && outcome.imagePath != null) {
        final aiResult = await analyzer.analyzeImagePath(
          outcome.imagePath!,
          fileName: outcome.fileName,
          imageBytes: outcome.imageBytes,
          scanMode: 'barcode',
        );
        if (aiResult.provider == 'gemini_vision' && !aiResult.isNotFood) {
          final aiBarcode = aiResult.facts.barcode;
          if (aiBarcode != null && aiBarcode.length >= 8) {
            final res = await _repository.lookupBarcode(aiBarcode);
            final found = res.fold((_) => null, (f) => f);
            if (found != null) {
              emit(
                state.copyWith(
                  isScanning: false,
                  scannedDraft: found,
                  message: 'Đã nhận diện mã vạch $aiBarcode: ${found.name}',
                ),
              );
              return;
            }
          }
          emit(
            state.copyWith(
              isScanning: false,
              scannedDraft: aiResult.facts,
              message: aiBarcode != null && aiBarcode.isNotEmpty
                  ? 'AI đọc mã vạch $aiBarcode: ${aiResult.facts.name}'
                  : 'AI nhận diện sản phẩm: ${aiResult.facts.name}',
            ),
          );
          return;
        }
      }

      emit(
        state.copyWith(
          isScanning: false,
          message:
              'Không phát hiện mã vạch rõ nét trong ảnh. Hãy chụp gần, đủ sáng và thẳng hàng mã vạch nhé.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isScanning: false,
          message: 'Lỗi quét mã vạch: $e',
        ),
      );
    }
  }

  Future<void> scanLabelOcr({ImageSource source = ImageSource.camera}) async {
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final outcome = await _scanner.scanNutritionLabelOutcome(source: source);
      if (outcome.cancelled) {
        emit(state.copyWith(isScanning: false));
        return;
      }
      if (outcome.facts != null) {
        final facts = outcome.facts!;
        emit(
          state.copyWith(
            isScanning: false,
            scannedDraft: facts,
            message: 'OCR thành công: ${facts.calories} kcal',
          ),
        );
        return;
      }

      // On-device OCR couldn't parse a complex/curved label -> fall back to Cloud Vision label reader.
      final analyzer = _photoAnalyzer;
      if (analyzer != null && outcome.imagePath != null) {
        final aiResult = await analyzer.analyzeImagePath(
          outcome.imagePath!,
          fileName: outcome.fileName,
          imageBytes: outcome.imageBytes,
          scanMode: 'label',
        );
        if (aiResult.provider == 'gemini_vision' && !aiResult.isNotFood) {
          final labelFacts = NutritionFacts(
            name: aiResult.facts.name,
            calories: aiResult.facts.calories,
            proteinG: aiResult.facts.proteinG,
            carbsG: aiResult.facts.carbsG,
            fatG: aiResult.facts.fatG,
            source: 'ocr',
          );
          emit(
            state.copyWith(
              isScanning: false,
              scannedDraft: labelFacts,
              message:
                  'AI đọc nhãn thành công: ${labelFacts.name} · ${labelFacts.calories} kcal',
            ),
          );
          return;
        }
      }

      emit(
        state.copyWith(
          isScanning: false,
          message:
              'Không đọc được thông số dinh dưỡng từ ảnh nhãn. Hãy chụp cận cảnh rõ bảng "Thông tin dinh dưỡng / Nutrition Facts".',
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
