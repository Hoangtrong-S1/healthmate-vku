import 'dart:convert';

import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:http/http.dart' as http;

class OpenFoodFactsDataSource {
  OpenFoodFactsDataSource({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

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
    final clean = barcode.trim();
    if (clean.isEmpty) return null;

    final uri = Uri.parse(
      'https://world.openfoodfacts.org/api/v2/product/$clean.json'
      '?fields=product_name,product_name_vi,brands,nutriments',
    );
    final res = await _client.get(
      uri,
      headers: {'User-Agent': 'HealthMateVKU/1.0 (Capstone)'},
    ).timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) return null;
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    if (body['status'] != 1) return null;

    final product = body['product'] as Map<String, dynamic>?;
    if (product == null) return null;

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
        const ['carbohydrates_100g', 'carbohydrates_serving', 'carbohydrates'],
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
