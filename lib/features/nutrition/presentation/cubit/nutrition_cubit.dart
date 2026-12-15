import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';
import 'package:image_picker/image_picker.dart';

class NutritionCubit extends Cubit<NutritionState> {
  NutritionCubit({
    required NutritionRepository repository,
    required MlKitFoodScannerService scanner,
  })  : _repository = repository,
        _scanner = scanner,
        super(const NutritionState());

  final NutritionRepository _repository;
  final MlKitFoodScannerService _scanner;

  Future<void> loadTodayMeals(String userId) async {
    emit(state.copyWith(isLoading: true, clearMessage: true));
    final res = await _repository.getMealsForDate(
      userId: userId,
      date: DateTime.now(),
    );
    res.fold(
      (f) => emit(state.copyWith(isLoading: false, message: f.message)),
      (meals) => emit(state.copyWith(isLoading: false, meals: meals)),
    );
  }

  Future<void> addMeal({
    required String userId,
    required MealType mealType,
    required NutritionFacts facts,
  }) async {
    final res = await _repository.addMeal(
      userId: userId,
      mealType: mealType,
      facts: facts,
    );
    await res.fold(
      (f) async => emit(state.copyWith(message: f.message)),
      (_) async {
        emit(state.copyWith(clearDraft: true, message: 'Đã thêm "${facts.name}"'));
        await loadTodayMeals(userId);
      },
    );
  }

  Future<void> deleteMeal({
    required String userId,
    required String mealId,
  }) async {
    await _repository.deleteMeal(mealId);
    await loadTodayMeals(userId);
  }

  Future<void> scanBarcode({ImageSource source = ImageSource.camera}) async {
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final code = await _scanner.scanBarcodeFromImage(source: source);
      if (code == null) {
        emit(state.copyWith(
          isScanning: false,
          message: 'Không phát hiện mã vạch trong ảnh.',
        ));
        return;
      }
      final res = await _repository.lookupBarcode(code);
      res.fold(
        (f) => emit(state.copyWith(isScanning: false, message: f.message)),
        (facts) => emit(state.copyWith(
          isScanning: false,
          scannedDraft: facts,
          message: 'Đã nhận diện mã vạch $code',
        )),
      );
    } catch (e) {
      emit(state.copyWith(
        isScanning: false,
        message: 'Lỗi quét mã vạch ML Kit: $e',
      ));
    }
  }

  Future<void> scanLabelOcr({ImageSource source = ImageSource.camera}) async {
    emit(state.copyWith(isScanning: true, clearMessage: true));
    try {
      final facts = await _scanner.scanNutritionLabel(source: source);
      if (facts == null) {
        emit(state.copyWith(
          isScanning: false,
          message: 'Không đọc được thông số dinh dưỡng từ ảnh nhãn.',
        ));
        return;
      }
      emit(state.copyWith(
        isScanning: false,
        scannedDraft: facts,
        message: 'OCR thành công: ${facts.calories} kcal',
      ));
    } catch (e) {
      emit(state.copyWith(
        isScanning: false,
        message: 'Lỗi quét OCR ML Kit: $e',
      ));
    }
  }

  void clearDraft() => emit(state.copyWith(clearDraft: true));
}
