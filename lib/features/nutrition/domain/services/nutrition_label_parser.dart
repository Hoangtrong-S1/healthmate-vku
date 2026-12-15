import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

/// Pure-Dart nutrition label parser used on top of Google ML Kit Text Recognition.
///
/// Extracts Energy (kcal), Protein, Carbs, and Fat from both English and
/// Vietnamese nutrition facts labels.
class NutritionLabelParser {
  const NutritionLabelParser._();

  static final _kcalPattern = RegExp(
    r'(?:calories|energy|năng\s*lượng|nang\s*luong|kcal)[^\d]{0,18}(\d{1,4}(?:[.,]\d)?)\s*(?:kcal|cal)?',
    caseSensitive: false,
  );
  static final _standaloneKcal = RegExp(
    r'(\d{1,4})\s*kcal\b',
    caseSensitive: false,
  );
  static final _proteinPattern = RegExp(
    r'(?:protein|chất\s*đạm|chat\s*dam|đạm|dam)[^\d]{0,16}(\d{1,3}(?:[.,]\d)?)\s*g?',
    caseSensitive: false,
  );
  static final _carbsPattern = RegExp(
    r'(?:carbohydrate|carbs?|tinh\s*bột|đường\s*bột|cacbohydrat)[^\d]{0,16}(\d{1,3}(?:[.,]\d)?)\s*g?',
    caseSensitive: false,
  );
  static final _fatPattern = RegExp(
    r'(?:total\s*fat|fat|chất\s*béo|chat\s*beo|lipid)[^\d]{0,16}(\d{1,3}(?:[.,]\d)?)\s*g?',
    caseSensitive: false,
  );

  static double? _parseNum(String? raw) {
    if (raw == null) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  static NutritionFacts? parse(String rawText, {String fallbackName = 'Thực phẩm quét nhãn'}) {
    final normalized = rawText.replaceAll('\n', ' ').trim();
    if (normalized.isEmpty) return null;

    final kcalMatch =
        _standaloneKcal.firstMatch(normalized) ?? _kcalPattern.firstMatch(normalized);
    final proteinMatch = _proteinPattern.firstMatch(normalized);
    final carbsMatch = _carbsPattern.firstMatch(normalized);
    final fatMatch = _fatPattern.firstMatch(normalized);

    final calories = _parseNum(kcalMatch?.group(1))?.round();
    final protein = _parseNum(proteinMatch?.group(1)) ?? 0;
    final carbs = _parseNum(carbsMatch?.group(1)) ?? 0;
    final fat = _parseNum(fatMatch?.group(1)) ?? 0;

    if (calories == null && protein == 0 && carbs == 0 && fat == 0) {
      return null;
    }

    final resolvedCalories =
        calories ?? ((protein * 4) + (carbs * 4) + (fat * 9)).round();

    return NutritionFacts(
      name: fallbackName,
      calories: resolvedCalories.clamp(0, 10000),
      proteinG: protein.clamp(0, 500),
      carbsG: carbs.clamp(0, 1000),
      fatG: fat.clamp(0, 500),
      source: 'ocr',
    );
  }
}
