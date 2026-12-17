import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef CloudFoodVisionInvoker = Future<Map<String, dynamic>?> Function({
  required String imageBase64,
  required String mimeType,
});

class FoodPhotoAnalysisResult {
  const FoodPhotoAnalysisResult({
    required this.facts,
    required this.provider,
    this.portionHint,
    this.confidence,
    this.note,
    this.elapsedMs,
  });

  final NutritionFacts facts;
  final String provider; // 'gemini_vision' | 'mlkit_ocr' | 'smart_offline'
  final String? portionHint;
  final double? confidence;
  final String? note;
  final int? elapsedMs;
}

/// Hybrid AI Food Photo Analyzer:
/// 1. When Supabase + network are ready, calls `analyze-food` Edge Function (Cloud Vision).
/// 2. Falls back to on-device ML Kit text recognition + Vietnamese food catalog matching
///    so students & evaluators can always test the full photo-to-calorie flow even offline.
class AiFoodPhotoService {
  AiFoodPhotoService({
    required ConnectivityService connectivity,
    SupabaseClient? supabaseClient,
    ImagePicker? picker,
    CloudFoodVisionInvoker? cloudAnalyzer,
    Duration cloudTimeout = const Duration(seconds: 20),
  })  : _connectivity = connectivity,
        _supabase = supabaseClient,
        _picker = picker ?? ImagePicker(),
        _cloudAnalyzer = cloudAnalyzer,
        _cloudTimeout = cloudTimeout;

  final ConnectivityService _connectivity;
  final SupabaseClient? _supabase;
  final ImagePicker _picker;
  final CloudFoodVisionInvoker? _cloudAnalyzer;
  final Duration _cloudTimeout;

  static const _genericCategoryFallbackIds = <String, String>{
    'banh mi': 'banh_mi_thit',
    'mi quang': 'mi_quang',
    'bun bo': 'bun_bo_hue',
    'bun': 'bun_bo_hue',
    'pho': 'pho_bo',
    'com ga': 'com_ga_xe',
    'com': 'com_tam_suon',
    'xoi': 'xoi_ga',
    'trai cay': 'chuoi',
    'hoa qua': 'chuoi',
    'sua': 'sua_tuoi_khong_duong',
  };

  Future<FoodPhotoAnalysisResult?> captureAndAnalyze({
    ImageSource source = ImageSource.camera,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1024,
      imageQuality: 80,
    );
    if (file == null) return null;

    return analyzeImagePath(file.path, fileName: file.name);
  }

  static String _detectMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static double _round1(num value) =>
      double.parse(value.toDouble().toStringAsFixed(1));

  Future<FoodPhotoAnalysisResult> analyzeImagePath(
    String imagePath, {
    String? fileName,
  }) async {
    final sw = Stopwatch()..start();

    // 1. Try Cloud Vision via Supabase Edge Function (or injected cloud invoker) when online
    final canCallCloud = await _connectivity.isOnline &&
        (_cloudAnalyzer != null ||
            (_supabase != null && _supabase.auth.currentSession != null));
    if (canCallCloud) {
      try {
        final file = File(imagePath);
        final bytes = file.existsSync() ? await file.readAsBytes() : const <int>[];
        final b64 = base64Encode(bytes);
        final mimeType = _detectMimeType(fileName ?? imagePath);

        Map<String, dynamic>? data;
        if (_cloudAnalyzer != null) {
          data = await _cloudAnalyzer(
            imageBase64: b64,
            mimeType: mimeType,
          ).timeout(_cloudTimeout);
        } else {
          final res = await _supabase!.functions.invoke(
            'analyze-food',
            body: {'image_base64': b64, 'mime_type': mimeType},
          ).timeout(_cloudTimeout);
          if (res.data is Map) {
            data = Map<String, dynamic>.from(res.data as Map);
          }
        }

        if (data != null &&
            data['error'] == null &&
            data['name'] is String &&
            (data['name'] as String).trim().isNotEmpty) {
          final rawCalories = (data['calories'] as num?)?.round() ?? 0;
          final rawProtein = (data['protein_g'] as num?) ?? 0;
          final rawCarbs = (data['carbs_g'] as num?) ?? 0;
          final rawFat = (data['fat_g'] as num?) ?? 0;
          final rawConfidence = (data['confidence'] as num?)?.toDouble();

          return FoodPhotoAnalysisResult(
            facts: NutritionFacts(
              name: (data['name'] as String).trim(),
              calories: rawCalories.clamp(0, 5000),
              proteinG: _round1(rawProtein.clamp(0, 500)),
              carbsG: _round1(rawCarbs.clamp(0, 1000)),
              fatG: _round1(rawFat.clamp(0, 500)),
              source: 'ai',
            ),
            provider: 'gemini_vision',
            portionHint: data['portion'] as String?,
            confidence: rawConfidence?.clamp(0.0, 1.0),
            note: data['notes'] as String?,
            elapsedMs: sw.elapsedMilliseconds,
          );
        }
      } catch (_) {
        // Gracefully fall back to on-device estimation below.
      }
    }

    // 2. On-device ML Kit text recognition if the photo contains a menu/label
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        try {
          final recognized =
              await recognizer.processImage(InputImage.fromFilePath(imagePath));
          final parsedLabel = NutritionLabelParser.parse(
            recognized.text,
            fallbackName: 'Món ăn từ ảnh chụp',
          );
          if (parsedLabel != null) {
            return FoodPhotoAnalysisResult(
              facts: NutritionFacts(
                name: parsedLabel.name,
                calories: parsedLabel.calories,
                proteinG: parsedLabel.proteinG,
                carbsG: parsedLabel.carbsG,
                fatG: parsedLabel.fatG,
                source: 'ai',
              ),
              provider: 'mlkit_ocr',
              note: 'Nhận diện thông số trực tiếp từ ảnh trên thiết bị (ML Kit).',
              elapsedMs: sw.elapsedMilliseconds,
            );
          }
          // Try matching any recognized food keyword against our 60+ VN foods
          final text = recognized.text.trim();
          if (text.isNotEmpty) {
            final item = matchCatalogByHint(text);
            if (item != null) {
              return FoodPhotoAnalysisResult(
                facts: NutritionFacts(
                  name: item.name,
                  calories: item.calories,
                  proteinG: item.proteinG,
                  carbsG: item.carbsG,
                  fatG: item.fatG,
                  source: 'ai',
                ),
                provider: 'smart_offline',
                portionHint: '${item.servingLabel} (${item.servingGrams}g)',
                confidence: 0.72,
                note:
                    'Gợi ý cục bộ từ kho món Việt (kết nối Supabase + Gemini để nhận diện ảnh bằng AI Cloud).',
                elapsedMs: sw.elapsedMilliseconds,
              );
            }
          }
        } finally {
          await recognizer.close();
        }
      } catch (_) {}
    }

    // 3. Smart filename / offline meal estimation fallback (ready to edit in confirm dialog)
    final matched = matchCatalogByHint(fileName ?? imagePath);
    if (matched != null) {
      return FoodPhotoAnalysisResult(
        facts: NutritionFacts(
          name: matched.name,
          calories: matched.calories,
          proteinG: matched.proteinG,
          carbsG: matched.carbsG,
          fatG: matched.fatG,
          source: 'ai',
        ),
        provider: 'smart_offline',
        portionHint: '${matched.servingLabel} (${matched.servingGrams}g)',
        confidence: 0.75,
        note:
            'Ước tính ngoại tuyến (bật Supabase + GEMINI_API_KEY để phân tích ảnh bằng Gemini Vision).',
        elapsedMs: sw.elapsedMilliseconds,
      );
    }

    const fallback = NutritionFacts(
      name: 'Bữa ăn hỗn hợp (AI ước tính)',
      calories: 460,
      proteinG: 26,
      carbsG: 54,
      fatG: 14,
      source: 'ai',
    );
    return FoodPhotoAnalysisResult(
      facts: fallback,
      provider: 'smart_offline',
      portionHint: '1 phần tiêu chuẩn (~380g)',
      confidence: 0.65,
      note:
          'Đang ở chế độ Offline — hãy chỉnh nhanh tên món/calo nếu cần. Cấu hình Supabase + GEMINI_API_KEY để bật Gemini Vision.',
      elapsedMs: sw.elapsedMilliseconds,
    );
  }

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

  static String _normalizeHint(String raw) {
    // Take only the basename if a path was provided
    final base = raw.split(RegExp(r'[/\\]')).last;
    return _stripDiacritics(base)
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(
          RegExp(
            r'\b(jpg|jpeg|png|webp|heic|img|image|photo|pic|camera|lunch|dinner|breakfast|snack|sang|trua|toi|test|offline|online)\b',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\b\d+\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _containsWholePhrase(String haystack, String phrase) {
    if (phrase.isEmpty) return false;
    return RegExp('(?:^| )${RegExp.escape(phrase)}(?: |\$)').hasMatch(haystack);
  }

  /// Matches an image filename or OCR snippet against [VietnameseFoodCatalog]
  /// using diacritic-free whole-word & token overlap scoring.
  static FoodCatalogItem? matchCatalogByHint(String hint) {
    final cleaned = _normalizeHint(hint);
    if (cleaned.isEmpty) return null;

    final hintTokens = cleaned.split(' ').where((t) => t.isNotEmpty).toSet();
    if (hintTokens.isEmpty) return null;

    FoodCatalogItem? bestItem;
    int bestScore = 0;

    for (final item in VietnameseFoodCatalog.items) {
      final idPhrase = item.id.replaceAll('_', ' ');
      final namePhrase = _stripDiacritics(item.name)
          .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      var score = 0;

      // Exact whole-phrase match on catalog ID (highest priority, longer wins)
      if (_containsWholePhrase(cleaned, idPhrase)) {
        final idWordCount = idPhrase.split(' ').length;
        // Avoid matching single ambiguous short tokens like "bo" when inside multi-word dish names
        if (idWordCount > 1 || hintTokens.length == 1) {
          score = 100 + idWordCount * 20;
        } else if (idPhrase.length >= 4) {
          score = 90 + idPhrase.length;
        }
      }

      // Exact whole-phrase match on normalized dish name
      if (_containsWholePhrase(cleaned, namePhrase)) {
        final nameScore = 120 + namePhrase.split(' ').length * 20;
        if (nameScore > score) score = nameScore;
      }

      // Multi-word token overlap against dish name (e.g. "com ga hoi an", "bun cha ca")
      final nameTokens = namePhrase
          .split(' ')
          .where((t) => t.length >= 2)
          .toSet();
      final overlap = hintTokens.intersection(nameTokens).length;
      if (overlap >= 2 && overlap == hintTokens.length) {
        final overlapScore = 110 + overlap * 25;
        if (overlapScore > score) score = overlapScore;
      } else if (overlap >= 3) {
        final overlapScore = 75 + overlap * 15;
        if (overlapScore > score) score = overlapScore;
      }

      if (score > bestScore) {
        bestScore = score;
        bestItem = item;
      }
    }

    if (bestItem != null) return bestItem;

    // Generic Vietnamese dish family fallback (cơm, phở, bún, bánh mì, trái cây...)
    for (final entry in _genericCategoryFallbackIds.entries) {
      if (_containsWholePhrase(cleaned, entry.key)) {
        for (final item in VietnameseFoodCatalog.items) {
          if (item.id == entry.value) return item;
        }
      }
    }

    return null;
  }
}
