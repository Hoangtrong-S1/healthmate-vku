import 'dart:convert';

import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:http/http.dart' as http;

class OpenFoodFactsDataSource {
  OpenFoodFactsDataSource({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<NutritionFacts?> fetchByBarcode(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;

    final uri = Uri.parse(
      'https://world.openfoodfacts.org/api/v2/product/$clean.json'
      '?fields=product_name,nutriments',
    );
    final res = await _client.get(
      uri,
      headers: {'User-Agent': 'HealthMateVKU/1.0 (Capstone)'},
    ).timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['status'] != 1) return null;

    final product = body['product'] as Map<String, dynamic>?;
    if (product == null) return null;

    final nutriments =
        (product['nutriments'] as Map<String, dynamic>?) ?? const {};
    final name = (product['product_name'] as String?)?.trim();

    return NutritionFacts(
      name: (name != null && name.isNotEmpty) ? name : 'Sản phẩm #$clean',
      calories: ((nutriments['energy-kcal_100g'] as num?) ??
              (nutriments['energy-kcal'] as num?) ??
              0)
          .round(),
      proteinG: ((nutriments['proteins_100g'] as num?) ?? 0).toDouble(),
      carbsG: ((nutriments['carbohydrates_100g'] as num?) ?? 0).toDouble(),
      fatG: ((nutriments['fat_100g'] as num?) ?? 0).toDouble(),
      source: 'barcode',
      barcode: clean,
    );
  }
}
