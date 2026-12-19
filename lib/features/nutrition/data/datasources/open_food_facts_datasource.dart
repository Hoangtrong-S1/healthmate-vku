import 'dart:convert';

import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:http/http.dart' as http;

class OpenFoodFactsDataSource {
  OpenFoodFactsDataSource({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  /// Offline fallback catalog of popular Vietnamese & test EAN-13 barcodes
  /// (used when Open Food Facts has no record or the device is offline).
  static const Map<String, NutritionFacts> localFallbackBarcodes = {
    '8935217400058': NutritionFacts(
      name: 'Sữa tươi tiệt trùng TH true MILK ít đường (180ml)',
      calories: 112,
      proteinG: 5.4,
      carbsG: 10.6,
      fatG: 5.4,
      source: 'barcode',
      barcode: '8935217400058',
    ),
    '3017620422003': NutritionFacts(
      name: 'Nutella Bơ hạt phỉ phết bánh (100g)',
      calories: 539,
      proteinG: 6.3,
      carbsG: 57.5,
      fatG: 30.9,
      source: 'barcode',
      barcode: '3017620422003',
    ),
    '8934673101122': NutritionFacts(
      name: 'Sữa tươi Vinamilk 100% có đường (180ml)',
      calories: 132,
      proteinG: 5.4,
      carbsG: 14.4,
      fatG: 5.8,
      source: 'barcode',
      barcode: '8934673101122',
    ),
    '8934673501120': NutritionFacts(
      name: 'Sữa tươi Vinamilk 100% ít đường (180ml)',
      calories: 115,
      proteinG: 5.4,
      carbsG: 10.8,
      fatG: 5.6,
      source: 'barcode',
      barcode: '8934673501120',
    ),
    '8934588012228': NutritionFacts(
      name: 'Sữa đậu nành Fami Nguyên Chất (200ml)',
      calories: 118,
      proteinG: 5.0,
      carbsG: 17.4,
      fatG: 3.2,
      source: 'barcode',
      barcode: '8934588012228',
    ),
    '8934804026218': NutritionFacts(
      name: 'Sữa lúa mạch Nestlé Milo (180ml)',
      calories: 110,
      proteinG: 2.9,
      carbsG: 17.5,
      fatG: 3.2,
      source: 'barcode',
      barcode: '8934804026218',
    ),
    '8934563138165': NutritionFacts(
      name: 'Mì ăn liền Hảo Hảo Tôm Chua Cay (75g)',
      calories: 350,
      proteinG: 6.9,
      carbsG: 51.4,
      fatG: 13.0,
      source: 'barcode',
      barcode: '8934563138165',
    ),
    '8936017360016': NutritionFacts(
      name: 'Mì khoai tây Omachi Xốt Bò Hầm (80g)',
      calories: 365,
      proteinG: 7.2,
      carbsG: 53.0,
      fatG: 13.8,
      source: 'barcode',
      barcode: '8936017360016',
    ),
    '8935049500544': NutritionFacts(
      name: 'Nước giải khát Coca-Cola (330ml)',
      calories: 139,
      proteinG: 0.0,
      carbsG: 35.0,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8935049500544',
    ),
    '8934588232114': NutritionFacts(
      name: 'Nước giải khát Pepsi (330ml)',
      calories: 138,
      proteinG: 0.0,
      carbsG: 35.6,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8934588232114',
    ),
    '8934588063053': NutritionFacts(
      name: 'Nước tăng lực Sting Dâu (330ml)',
      calories: 180,
      proteinG: 0.0,
      carbsG: 45.0,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8934588063053',
    ),
    '8934588843051': NutritionFacts(
      name: 'Nước bù khoáng Revive Chanh Muối (390ml)',
      calories: 80,
      proteinG: 0.0,
      carbsG: 20.0,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8934588843051',
    ),
    '8935049501053': NutritionFacts(
      name: 'Sữa trái cây Nutri Boost Hương Cam (297ml)',
      calories: 175,
      proteinG: 3.0,
      carbsG: 39.0,
      fatG: 0.9,
      source: 'barcode',
      barcode: '8935049501053',
    ),
    '8934680015016': NutritionFacts(
      name: 'Bánh ChocoPie Orion (1 cái 33g)',
      calories: 150,
      proteinG: 1.8,
      carbsG: 21.0,
      fatG: 6.5,
      source: 'barcode',
      barcode: '8934680015016',
    ),
    '8936036020014': NutritionFacts(
      name: 'Thức uống bổ sung ion Pocari Sweat (350ml)',
      calories: 88,
      proteinG: 0.0,
      carbsG: 22.0,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8936036020014',
    ),
    '8935001711123': NutritionFacts(
      name: 'Nước tinh khiết Aquafina (500ml)',
      calories: 0,
      proteinG: 0.0,
      carbsG: 0.0,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8935001711123',
    ),
    '8934804011122': NutritionFacts(
      name: 'Nước khoáng thiên nhiên LaVie (500ml)',
      calories: 0,
      proteinG: 0.0,
      carbsG: 0.0,
      fatG: 0.0,
      source: 'barcode',
      barcode: '8934804011122',
    ),
  };

  static double _round1(num value) =>
      double.parse(value.toDouble().toStringAsFixed(1));

  static double _pickMacro(Map<String, dynamic> nutriments, List<String> keys) {
    for (final key in keys) {
      final raw = nutriments[key];
      if (raw is num) return _round1(raw);
      if (raw is String) {
        final parsed = double.tryParse(raw.replaceAll(',', '.'));
        if (parsed != null) return _round1(parsed);
      }
    }
    return 0;
  }

  static int _pickCalories(Map<String, dynamic> nutriments) {
    for (final key in const [
      'energy-kcal_100g',
      'energy-kcal',
      'energy-kcal_serving',
    ]) {
      final raw = nutriments[key];
      if (raw is num && raw >= 0) return raw.round();
    }
    for (final key in const ['energy-kj_100g', 'energy_100g', 'energy']) {
      final raw = nutriments[key];
      if (raw is num && raw > 0) return (raw / 4.184).round();
    }
    return 0;
  }

  Future<NutritionFacts?> fetchByBarcode(String barcode) async {
    final clean = barcode.replaceAll(RegExp(r'\s+'), '').trim();
    if (clean.isEmpty) return null;

    try {
      final uri = Uri.parse(
        'https://world.openfoodfacts.org/api/v2/product/$clean.json'
        '?fields=product_name,product_name_vi,brands,nutriments',
      );
      final res = await _client.get(
        uri,
        headers: {'User-Agent': 'HealthMateVKU/1.0 (Capstone)'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final body =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        if (body['status'] == 1) {
          final product = body['product'] as Map<String, dynamic>?;
          if (product != null) {
            final nutriments =
                (product['nutriments'] as Map<String, dynamic>?) ?? const {};
            final viName = (product['product_name_vi'] as String?)?.trim();
            final defaultName = (product['product_name'] as String?)?.trim();
            final brand = (product['brands'] as String?)?.trim();

            final resolvedName = (viName != null && viName.isNotEmpty)
                ? viName
                : (defaultName != null && defaultName.isNotEmpty)
                    ? defaultName
                    : (brand != null && brand.isNotEmpty)
                        ? '$brand (#$clean)'
                        : 'Sản phẩm #$clean';

            return NutritionFacts(
              name: resolvedName,
              calories: _pickCalories(nutriments),
              proteinG: _pickMacro(
                nutriments,
                const ['proteins_100g', 'proteins_serving', 'proteins'],
              ),
              carbsG: _pickMacro(
                nutriments,
                const [
                  'carbohydrates_100g',
                  'carbohydrates_serving',
                  'carbohydrates',
                ],
              ),
              fatG: _pickMacro(
                nutriments,
                const ['fat_100g', 'fat_serving', 'fat'],
              ),
              source: 'barcode',
              barcode: clean,
            );
          }
        }
      }
    } catch (_) {
      // Fall through to local Vietnamese barcode catalog on network/timeout errors.
    }

    return localFallbackBarcodes[clean];
  }
}
