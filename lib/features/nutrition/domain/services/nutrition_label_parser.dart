import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

/// Pure-Dart nutrition label parser used on top of Google ML Kit Text Recognition.
///
/// Extracts Energy (kcal / kJ), Protein, Carbs, and Fat from both English and
/// Vietnamese nutrition facts labels (including bilingual labels, decimal commas,
/// and diacritic-stripped OCR output from ML Kit Latin script).
class NutritionLabelParser {
  const NutritionLabelParser._();

  static final _perServingNoise = RegExp(
    r'(?:/|\bper\b|\btrong\b|\bmoi\b)\s*\d+(?:[.,]\d+)?\s*(?:ml|g|gam|gr)\b',
    caseSensitive: false,
  );

  static final _standaloneKcal = RegExp(
    r'(?<![\d.,])(\d{1,4}(?:[.,]\d{1,2})?)\s*kcal\b',
    caseSensitive: false,
  );

  static final _kcalPattern = RegExp(
    r'\b(?:calories?|calo|energy|nang\s*luong)\b[^0-9]{0,32}(?:<\s*)?(\d{1,4}(?:[.,]\d{1,2})?)(?![\d.,])(?!\s*(?:kj|ml|%)\b)\s*(?:kcal|cal)?',
    caseSensitive: false,
  );

  static final _kjPattern = RegExp(
    r'(?<![\d.,])(\d{2,5}(?:[.,]\d{1,2})?)\s*kj\b',
    caseSensitive: false,
  );

  static final _proteinPattern = RegExp(
    r'\b(?:protein|chat\s*dam|tong\s*(?:chat\s*)?dam|dam(?!\s*bao))\b[^0-9]{0,32}(?:<\s*)?(\d{1,3}(?:[.,]\d{1,2})?)(?![\d.,])(?!\s*(?:%|ml|kcal|kj)\b)\s*(?:g|gam|gr)?',
    caseSensitive: false,
  );

  static final _carbsPattern = RegExp(
    r'\b(?:total\s*carbohydrates?|tong\s*(?:luong\s*)?(?:carbohydrat\w*|duong\s*bot|chat\s*bot\s*duong)|carbohydrat\w*|cacbon?hydrat\w*|hydrat\s*cacbon|chat\s*bot\s*duong|tinh\s*bot|duong\s*bot|carbs?)\b[^0-9]{0,34}(?:<\s*)?(\d{1,3}(?:[.,]\d{1,2})?)(?![\d.,])(?!\s*(?:%|ml|kcal|kj)\b)\s*(?:g|gam|gr)?',
    caseSensitive: false,
  );

  static final _totalFatPattern = RegExp(
    r'\b(?:total\s*fat|tong\s*(?:luong\s*)?chat\s*beo|chat\s*beo\s*tong(?:\s*so)?)\b[^0-9]{0,32}(?:<\s*)?(\d{1,3}(?:[.,]\d{1,2})?)(?![\d.,])(?!\s*(?:%|ml|kcal|kj)\b)\s*(?:g|gam|gr)?',
    caseSensitive: false,
  );

  static final _fatPattern = RegExp(
    r'\b(?:chat\s*beo(?!\s*(?:bao\s*hoa|chuyen\s*hoa|khong\s*bao\s*hoa|trans))|lipid|(?<!saturated\s)(?<!trans\s)fat)\b[^0-9]{0,32}(?:<\s*)?(\d{1,3}(?:[.,]\d{1,2})?)(?![\d.,])(?!\s*(?:%|ml|kcal|kj)\b)\s*(?:g|gam|gr)?',
    caseSensitive: false,
  );

  static String _stripDiacritics(String input) {
    const from =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const to =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    var lower = input.toLowerCase();
    for (var i = 0; i < from.length; i++) {
      lower = lower.replaceAll(from[i], to[i]);
    }
    return lower;
  }

  static double? _parseNum(String? raw) {
    if (raw == null) return null;
    final parsed = double.tryParse(raw.replaceAll(',', '.'));
    if (parsed == null) return null;
    return double.parse(parsed.toStringAsFixed(1));
  }

  static NutritionFacts? parse(
    String rawText, {
    String fallbackName = 'Thực phẩm quét nhãn',
  }) {
    final collapsed = rawText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.isEmpty) return null;

    final ascii = _stripDiacritics(collapsed);
    final cleaned = ascii.replaceAll(_perServingNoise, ' ');

    final kcalMatch =
        _standaloneKcal.firstMatch(cleaned) ?? _kcalPattern.firstMatch(cleaned);
    final kjMatch = kcalMatch == null ? _kjPattern.firstMatch(cleaned) : null;

    final proteinMatch = _proteinPattern.firstMatch(cleaned);
    final carbsMatch = _carbsPattern.firstMatch(cleaned);
    final fatMatch =
        _totalFatPattern.firstMatch(cleaned) ?? _fatPattern.firstMatch(cleaned);

    int? calories = _parseNum(kcalMatch?.group(1))?.round();
    if (calories == null && kjMatch != null) {
      final kj = _parseNum(kjMatch.group(1));
      if (kj != null) {
        calories = (kj / 4.184).round();
      }
    }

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
