import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:uuid/uuid.dart';

class _OfflineConnectivity implements ConnectivityService {
  @override
  Future<bool> get isOnline async => false;

  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

void main() {
  test('NutritionLabelParser extracts English nutrition facts from ML Kit OCR',
      () {
    const raw = '''
    Nutrition Facts
    Serving Size 1 cup (240ml)
    Calories 180 kcal
    Total Fat 6.5g
    Carbohydrate 22g
    Protein 8g
    ''';

    final parsed = NutritionLabelParser.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.calories, 180);
    expect(parsed.fatG, 6.5);
    expect(parsed.carbsG, 22);
    expect(parsed.proteinG, 8);
    expect(parsed.source, 'ocr');
  });

  test('NutritionLabelParser extracts Vietnamese label facts', () {
    const raw = '''
    Giá trị dinh dưỡng / 100ml
    Năng lượng: 72 kcal
    Chất đạm: 3,2 g
    Chất béo: 3,5 g
    Carbohydrate: 7,0 g
    ''';

    final parsed = NutritionLabelParser.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.calories, 72);
    expect(parsed.proteinG, 3.2);
    expect(parsed.fatG, 3.5);
    expect(parsed.carbsG, 7.0);
  });

  test('AiCoachRepositoryImpl provides grounded on-device reply when offline',
      () async {
    final repo = AiCoachRepositoryImpl(
      connectivity: _OfflineConnectivity(),
      uuid: const Uuid(),
    );
    const snapshot = HealthSnapshot(
      fullName: 'Hoàng',
      bmi: 22.1,
      waterMl: 1200,
      waterGoalMl: 2200,
      sleepHours: 6.5,
      sleepGoalHours: 7.5,
      caloriesIntake: 1400,
      calorieGoal: 2000,
      workoutMinutes: 25,
      caloriesBurned: 210,
    );

    final res = await repo.askCoach(
      prompt: 'Tôi cần uống thêm bao nhiêu nước?',
      snapshot: snapshot,
    );
    expect(res.isRight(), isTrue);
    final msg = res.getOrElse(() => throw StateError('expected reply'));
    expect(msg.provider, 'on_device');
    expect(msg.text, contains('1200/2200 ml'));
    expect(msg.text, contains('bù mồ hôi'));
  });
}
