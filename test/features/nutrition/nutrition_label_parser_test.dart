import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

  test(
      'NutritionLabelParser parses Vinamilk bilingual label with decimal kcal & Hydrat cacbon',
      () {
    const raw = '''
    Đảm bảo 100% sữa bò tươi nguyên chất
    Giá trị dinh dưỡng trung bình trong 100 ml
    Năng lượng / Energy (kcal/100ml): 73,2 kcal
    Chất đạm / Protein: 3,0 g
    Chất béo / Fat: 3,5 g
    Chất béo bão hòa / Saturated Fat: 2,1 g
    Hydrat cacbon / Carbohydrate: 7,4 g
    ''';

    final parsed = NutritionLabelParser.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.calories, 73);
    expect(parsed.proteinG, 3.0);
    expect(parsed.fatG, 3.5);
    expect(parsed.carbsG, 7.4);
  });

  test(
      'NutritionLabelParser parses Vietnamese instant noodle & biscuit labels with kJ/kcal & Chất bột đường',
      () {
    const noodleLabel = '''
    THÔNG TIN DINH DƯỠNG (Giá trị trung bình / 75g)
    Năng lượng: 350 kcal
    Chất béo: 13,0 g
    Carbohydrat: 51,4 g
    Chất đạm: 6,9 g
    ''';
    final noodle = NutritionLabelParser.parse(noodleLabel);
    expect(noodle, isNotNull);
    expect(noodle!.calories, 350);
    expect(noodle.fatG, 13.0);
    expect(noodle.carbsG, 51.4);
    expect(noodle.proteinG, 6.9);

    const biscuitLabel = '''
    Thông tin dinh dưỡng / 100g
    Năng lượng / Energy: 2010 kJ / 480 kcal
    Tổng chất béo / Total Fat: 20,5 g
    Chất béo bão hòa: 9,8 g
    Chất bột đường / Total Carbohydrate: 67,0 g
    Chất đạm / Protein: 5,5 g
    ''';
    final biscuit = NutritionLabelParser.parse(biscuitLabel);
    expect(biscuit, isNotNull);
    expect(biscuit!.calories, 480);
    expect(biscuit.fatG, 20.5);
    expect(biscuit.carbsG, 67.0);
    expect(biscuit.proteinG, 5.5);
  });

  test(
      'NutritionLabelParser converts kJ-only labels and handles diacritic-stripped OCR output',
      () {
    const kjOnly = '''
    Thong tin dinh duong / 100ml
    Nang luong: 306 kJ
    Chat dam: 3,1g
    Duong bot: 4,8g
    Chat beo: 3,3g
    ''';
    final parsed = NutritionLabelParser.parse(kjOnly);
    expect(parsed, isNotNull);
    expect(parsed!.calories, 73);
    expect(parsed.proteinG, 3.1);
    expect(parsed.carbsG, 4.8);
    expect(parsed.fatG, 3.3);

    expect(NutritionLabelParser.parse('   '), isNull);
    expect(NutritionLabelParser.parse('Hạn sử dụng 12/2026'), isNull);
  });

  test(
      'NutritionLabelParser derives kcal from macros on multi-line OCR tables without energy line',
      () {
    const multilineNoKcal = '''
    Thành phần dinh dưỡng / 100g
    Chất đạm / Protein
    10,0 g (20%)
    Tinh bột / Carbs
    20,0 g (7%)
    Chất béo / Fat
    5,0 g (8%)
    ''';

    final parsed = NutritionLabelParser.parse(multilineNoKcal);
    expect(parsed, isNotNull);
    expect(parsed!.proteinG, 10.0);
    expect(parsed.carbsG, 20.0);
    expect(parsed.fatG, 5.0);
    // 10*4 + 20*4 + 5*9 = 165 kcal
    expect(parsed.calories, 165);
  });

  test(
      'NutritionLabelParser ignores saturated fat before total fat & supports Calo keyword',
      () {
    const raw = '''
    Thông tin dinh dưỡng / 1 gói
    Calo: 245
    Chất béo bão hòa: 4,2 g
    Tổng chất béo: 11,5 g
    Chất bột đường: 30,0 g
    Chất đạm: 5,2 g
    ''';

    final parsed = NutritionLabelParser.parse(raw);
    expect(parsed, isNotNull);
    expect(parsed!.calories, 245);
    expect(parsed.fatG, 11.5);
    expect(parsed.carbsG, 30.0);
    expect(parsed.proteinG, 5.2);
  });

  test(
      'OpenFoodFactsDataSource prioritizes Vietnamese product names, rounds macros & handles kJ fallback',
      () async {
    final mockResponses = <String, Map<String, dynamic>>{
      '8935217400058': {
        'status': 1,
        'product': {
          'product_name': 'TH -TRUE MILK pure 180ML x 4',
          'product_name_vi': 'Sữa TH true milk không đường 180ml',
          'brands': 'TH True Milk',
          'nutriments': {
            'energy-kcal_100g': 60.1,
            'proteins_100g': 3,
            'carbohydrates_100g': 4.6,
            'fat_100g': 3.3,
          },
        },
      },
      '8934588183133': {
        'status': 1,
        'product': {
          'product_name': '',
          'product_name_vi': 'Revive Chanh Muối',
          'brands': 'Revive',
          'nutriments': {
            'energy_100g': 92.0, // kJ fallback -> ~22 kcal
            'proteins_100g': 0,
            'carbohydrates_100g': 5.5,
            'fat_100g': 0,
          },
        },
      },
      '8936036026375': {
        'status': 1,
        'product': {
          'product_name': 'Custas Tiramisu',
          'product_name_vi': '',
          'brands': 'Orion',
          'nutriments': {
            'energy-kcal_100g': 468.838544,
            'proteins_100g': 4.26439,
            'carbohydrates_100g': 51.1727,
            'fat_100g': 25.58635,
          },
        },
      },
    };

    final ds = OpenFoodFactsDataSource(
      client: MockClient((request) async {
        final code = request.url.pathSegments.last.replaceAll('.json', '');
        final payload = mockResponses[code];
        if (payload == null) return http.Response('{"status":0}', 200);
        return http.Response.bytes(
          utf8.encode(jsonEncode(payload)),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final milk = await ds.fetchByBarcode('8935217400058');
    expect(milk, isNotNull);
    expect(milk!.name, 'Sữa TH true milk không đường 180ml');
    expect(milk.calories, 60);
    expect(milk.proteinG, 3.0);
    expect(milk.carbsG, 4.6);
    expect(milk.fatG, 3.3);
    expect(milk.source, 'barcode');

    final revive = await ds.fetchByBarcode('8934588183133');
    expect(revive, isNotNull);
    expect(revive!.name, 'Revive Chanh Muối');
    expect(revive.calories, 22);

    final custas = await ds.fetchByBarcode('8936036026375');
    expect(custas, isNotNull);
    expect(custas!.name, 'Custas Tiramisu');
    expect(custas.calories, 469);
    expect(custas.proteinG, 4.3);
    expect(custas.carbsG, 51.2);
    expect(custas.fatG, 25.6);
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

  test('MlKitFoodScannerService validates GTIN checksum & extracts OCR barcode digits',
      () {
    expect(MlKitFoodScannerService.isValidGtinChecksum('8935217400058'), isTrue);
    expect(MlKitFoodScannerService.isValidGtinChecksum('3017620422003'), isTrue);
    expect(MlKitFoodScannerService.isValidGtinChecksum('8935217400059'), isFalse);
    expect(MlKitFoodScannerService.isValidGtinChecksum('12345'), isFalse);

    expect(
      MlKitFoodScannerService.extractBarcodeFromOcrText(
        'TH true MILK\n8 935217 400058\nHSD 12/2026',
      ),
      '8935217400058',
    );
    expect(
      MlKitFoodScannerService.extractBarcodeFromOcrText('Hotline: 19001234'),
      isNull,
    );
  });

  test('OpenFoodFactsDataSource falls back to Vietnamese barcode catalog when offline/missing',
      () async {
    final ds = OpenFoodFactsDataSource(
      client: MockClient((_) async => throw Exception('Offline')),
    );

    final milk = await ds.fetchByBarcode('8935217400058');
    expect(milk, isNotNull);
    expect(milk!.name, contains('TH true MILK'));
    expect(milk.calories, 112);

    final unknown = await ds.fetchByBarcode('9999999999999');
    expect(unknown, isNull);
  });
}
