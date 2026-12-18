import 'dart:convert';

import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_coach_analyzer.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';

/// Parses natural-language Vietnamese/English health logs typed into AI Coach
/// (single or multi-intent in one sentence), e.g.:
/// - "Vừa uống 350ml nước"
/// - "Trưa nay ăn 1 tô phở bò và 2 quả trứng luộc"
/// - "Tối qua ngủ 6.5 tiếng, sáng nay cân 64.5 kg"
/// - "Mới chạy bộ 25 phút và uống 1 ly nước"
///
/// Works 100% offline with zero external dependencies and never hijacks questions.
class NaturalLogParser {
  const NaturalLogParser._();

  static const _questionCues = <String>[
    '?',
    'bao nhieu',
    'nen ',
    'co nen',
    'goi y',
    'la gi',
    'an gi',
    'tap gi',
    'uong gi',
    'tai sao',
    'lam sao',
    'the nao',
    'cham diem',
    'kiem tra',
    'phan tich',
    'danh gia',
    'lo trinh',
    'xu huong',
    'thuc don',
    'dau tim',
    'thuoc',
    'ke don',
    'chan doan',
  ];

  static bool _looksLikeQuestion(String norm) {
    for (final cue in _questionCues) {
      if (norm.contains(cue)) return true;
    }
    return false;
  }

  static CoachReplyDraft? tryParse({
    required String prompt,
    required HealthSnapshot snapshot,
  }) {
    final norm = _normalize(prompt);
    if (norm.length < 4 || _looksLikeQuestion(norm)) return null;

    final cards = <CoachCardItem>[];
    final actions = <CoachAction>[];
    final metrics = <CoachMetricChip>[];
    final summaryLines = <String>[];

    // 1. Water logging (e.g. "uong 350ml nuoc", "uong 0.5 lit", "uong 2 ly nuoc")
    final waterMl = _extractWaterMl(norm);
    if (waterMl != null) {
      final projected = snapshot.waterMl + waterMl;
      final pct = snapshot.waterGoalMl > 0
          ? ((projected / snapshot.waterGoalMl) * 100).round()
          : 100;
      final action = CoachAction(
        type: CoachActionType.addWater,
        label: 'Lưu +$waterMl ml',
        payload: '$waterMl',
      );
      cards.add(
        CoachCardItem(
          title: 'Nước uống · +$waterMl ml',
          subtitle: 'Sau khi lưu: $projected / ${snapshot.waterGoalMl} ml ($pct%)',
          badge: '+$waterMl ml',
          kind: 'water',
          action: action,
        ),
      );
      actions.add(action);
      metrics.add(
        CoachMetricChip(
          label: 'Nước mới',
          value: '$projected ml',
          isHighlight: true,
        ),
      );
      summaryLines.add('• **Nước uống:** +$waterMl ml (tổng dự kiến **$projected/${snapshot.waterGoalMl} ml**)');
    }

    // 2. Sleep logging (e.g. "ngu 6.5 tieng", "ngu 7h30", "ngu 7 gio ruoi")
    final sleep = _extractSleep(norm);
    if (sleep != null) {
      final (hours, quality) = sleep;
      final hStr = hours.toStringAsFixed(1);
      final action = CoachAction(
        type: CoachActionType.logSleep,
        label: 'Lưu ngủ ${hStr}h',
        payload: '$hStr|$quality',
      );
      cards.add(
        CoachCardItem(
          title: 'Giấc ngủ · $hStr giờ',
          subtitle: 'Chất lượng ước tính: $quality/5 sao · Mục tiêu ${snapshot.sleepGoalHours.toStringAsFixed(1)}h',
          badge: '${hStr}h',
          kind: 'sleep',
          action: action,
        ),
      );
      actions.add(action);
      metrics.add(CoachMetricChip(label: 'Giấc ngủ', value: '${hStr}h'));
      summaryLines.add('• **Giấc ngủ:** **$hStr giờ** (chất lượng $quality/5 sao)');
    }

    // 3. Weight logging (e.g. "can nang 64.5 kg", "nay can 65kg")
    final weightKg = _extractWeightKg(norm);
    if (weightKg != null) {
      final wStr = weightKg.toStringAsFixed(1);
      final diff = weightKg - snapshot.weightKg;
      final diffStr = diff.abs() < 0.05
          ? 'giữ nguyên'
          : '${diff > 0 ? '+' : ''}${diff.toStringAsFixed(1)} kg';
      final action = CoachAction(
        type: CoachActionType.logWeight,
        label: 'Lưu $wStr kg',
        payload: wStr,
      );
      cards.add(
        CoachCardItem(
          title: 'Cân nặng · $wStr kg',
          subtitle: 'So với hiện tại (${snapshot.weightKg.toStringAsFixed(1)} kg): $diffStr',
          badge: '$wStr kg',
          kind: 'weight',
          action: action,
        ),
      );
      actions.add(action);
      metrics.add(CoachMetricChip(label: 'Cân nặng', value: '$wStr kg'));
      summaryLines.add('• **Cân nặng:** **$wStr kg** ($diffStr)');
    }

    // 4. Workout logging (e.g. "chay bo 25 phut", "tap gym 45p", "hiit 15 phut")
    final workout = _extractWorkout(norm);
    if (workout != null) {
      final (activity, minutes) = workout;
      final sec = minutes * 60;
      final estKcal = WorkoutLog.estimateCalories(
        activityType: activity,
        durationSeconds: sec,
        weightKg: snapshot.weightKg,
      );
      final action = CoachAction(
        type: CoachActionType.logWorkout,
        label: 'Lưu $activity ${minutes}p',
        payload: '$activity|$sec',
      );
      cards.add(
        CoachCardItem(
          title: 'Tập luyện · $activity ($minutes phút)',
          subtitle: 'Ước tính tiêu hao ~$estKcal kcal theo chuẩn MET',
          badge: '-$estKcal kcal',
          kind: 'workout',
          action: action,
        ),
      );
      actions.add(action);
      metrics.add(CoachMetricChip(label: 'Đốt cháy', value: '~$estKcal kcal'));
      summaryLines.add('• **Tập luyện:** **$activity $minutes phút** (ước tính đốt **~$estKcal kcal**)');
    }

    // 5. Food / Meal logging (match catalog items or explicit kcal)
    final mealEntries = _extractFoods(norm);
    if (mealEntries.isNotEmpty) {
      var totalNewKcal = 0;
      var totalNewProtein = 0.0;
      for (final entry in mealEntries.take(3)) {
        final scaledKcal = (entry.item.calories * entry.multiplier).round();
        final scaledP = entry.item.proteinG * entry.multiplier;
        final scaledC = entry.item.carbsG * entry.multiplier;
        final scaledF = entry.item.fatG * entry.multiplier;
        totalNewKcal += scaledKcal;
        totalNewProtein += scaledP;

        final multLabel = entry.multiplier == 1.0
            ? entry.item.servingLabel
            : '${_formatMult(entry.multiplier)} × ${entry.item.servingLabel}';
        final payload = entry.multiplier == 1.0
            ? entry.item.id
            : '${entry.item.id}|${entry.multiplier.toStringAsFixed(2)}';
        final action = CoachAction(
          type: CoachActionType.addFood,
          label: 'Lưu ${entry.item.name}',
          payload: payload,
        );
        cards.add(
          CoachCardItem(
            title: entry.item.name,
            subtitle:
                '$multLabel · Đạm ${scaledP.round()}g · Carb ${scaledC.round()}g · Fat ${scaledF.round()}g',
            badge: '$scaledKcal kcal',
            kind: 'food',
            action: action,
          ),
        );
        actions.add(action);
        summaryLines.add(
          '• **${entry.item.name}** ($multLabel): **$scaledKcal kcal** · ${scaledP.round()}g đạm',
        );
      }
      final newTotal = snapshot.caloriesIntake + totalNewKcal;
      final remaining = snapshot.calorieGoal - newTotal;
      metrics.add(
        CoachMetricChip(
          label: 'Calo thêm',
          value: '+$totalNewKcal kcal',
          isHighlight: true,
        ),
      );
      metrics.add(
        CoachMetricChip(
          label: 'Còn lại',
          value: remaining >= 0 ? '$remaining kcal' : 'Vượt ${remaining.abs()}',
        ),
      );
      if (totalNewProtein >= 10) {
        metrics.add(
          CoachMetricChip(label: 'Đạm thêm', value: '+${totalNewProtein.round()}g'),
        );
      }
    } else {
      final customMeal = _extractCustomCalorieMeal(prompt, norm);
      if (customMeal != null) {
        final action = CoachAction(
          type: CoachActionType.addCustomMeal,
          label: 'Lưu ${customMeal.name}',
          payload: jsonEncode({
            'name': customMeal.name,
            'calories': customMeal.calories,
            'proteinG': customMeal.proteinG,
            'carbsG': customMeal.carbsG,
            'fatG': customMeal.fatG,
          }),
        );
        cards.add(
          CoachCardItem(
            title: customMeal.name,
            subtitle:
                'Ước tính nhanh · Đạm ${customMeal.proteinG.round()}g · Carb ${customMeal.carbsG.round()}g · Fat ${customMeal.fatG.round()}g',
            badge: '${customMeal.calories} kcal',
            kind: 'food',
            action: action,
          ),
        );
        actions.add(action);
        metrics.add(
          CoachMetricChip(
            label: 'Calo thêm',
            value: '+${customMeal.calories} kcal',
            isHighlight: true,
          ),
        );
        summaryLines.add('• **${customMeal.name}:** **${customMeal.calories} kcal**');
      }
    }

    if (cards.isEmpty) return null;

    return CoachReplyDraft(
      title: cards.length > 1
          ? 'Ghi nhật ký nhanh · ${cards.length} mục đã nhận diện'
          : 'Ghi nhật ký thông minh · Xác nhận 1 chạm',
      text: 'Mình đã tự động bóc tách dữ liệu từ tin nhắn của bạn:\n'
          '${summaryLines.join('\n')}\n\n'
          'Bấm nút **Lưu** trên từng thẻ bên dưới để cập nhật ngay vào nhật ký sức khỏe (SQLite + đồng bộ Cloud)!',
      metrics: metrics.take(3).toList(),
      cards: cards,
      actions: const [], // Each card carries its own 1-tap save button
      followUps: const [
        'Chấm điểm sức khỏe hôm nay',
        'Gợi ý bữa ăn tiếp theo hợp Calo',
      ],
    );
  }

  static int? _extractWaterMl(String norm) {
    final hasWaterContext = norm.contains('nuoc') ||
        norm.contains('ml') ||
        norm.contains('lit') ||
        norm.contains('ly') ||
        norm.contains('coc') ||
        norm.contains('chai');
    final hasDrinkCue = norm.contains('uong') ||
        norm.contains('ghi') ||
        norm.contains('them') ||
        norm.contains('vua') ||
        norm.contains('moi') ||
        norm.contains('ml');
    if (!hasWaterContext || !hasDrinkCue) return null;

    // 1. Direct ml: "350 ml", "350ml"
    final mlMatch = RegExp(r'(\d{2,4})\s*ml\b').firstMatch(norm);
    if (mlMatch != null) {
      final val = int.tryParse(mlMatch.group(1)!);
      if (val != null && val >= 50 && val <= 3000) return val;
    }

    // 2. Liters: "0.5 lit", "1,5 l", "1l nuoc"
    final lMatch =
        RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:lit|l)\b(?=\s|$|nuoc)').firstMatch(norm);
    if (lMatch != null) {
      final raw = double.tryParse(lMatch.group(1)!.replaceAll(',', '.'));
      if (raw != null && raw > 0 && raw <= 3.5) {
        return (raw * 1000).round();
      }
    }

    // 3. Cups / bottles: "2 ly nuoc", "1 chai nuoc"
    final cupMatch =
        RegExp(r'(\d+(?:[.,]\d+)?)\s*(ly|coc|chai)\s*(?:nuoc)?').firstMatch(norm);
    if (cupMatch != null && (norm.contains('nuoc') || norm.contains('uong'))) {
      final count = double.tryParse(cupMatch.group(1)!.replaceAll(',', '.')) ?? 1;
      final unit = cupMatch.group(2)!;
      final perUnit = unit == 'chai' ? 500 : 250;
      final ml = (count * perUnit).round();
      if (ml >= 100 && ml <= 3000) return ml;
    }

    return null;
  }

  static (double, int)? _extractSleep(String norm) {
    if (!norm.contains('ngu')) return null;

    // "7h30", "7 gio 30", "7g30"
    final hmMatch =
        RegExp(r'ngu[^0-9]{0,18}(\d{1,2})\s*(?:h|gio|g)\s*(\d{1,2})').firstMatch(norm);
    double? hours;
    if (hmMatch != null) {
      final h = int.tryParse(hmMatch.group(1)!) ?? 0;
      final m = int.tryParse(hmMatch.group(2)!) ?? 0;
      if (m < 60) hours = h + m / 60.0;
    }

    // "7 tieng ruoi", "7 gio ruoi"
    if (hours == null) {
      final halfMatch = RegExp(
        r'ngu[^0-9]{0,18}(\d{1,2})\s*(?:tieng|gio|h)\s*ruoi',
      ).firstMatch(norm);
      if (halfMatch != null) {
        final h = int.tryParse(halfMatch.group(1)!) ?? 0;
        hours = h + 0.5;
      }
    }

    // "6.5 tieng", "7,5 gio", "8h"
    if (hours == null) {
      final decMatch = RegExp(
        r'ngu[^0-9]{0,18}(\d{1,2}(?:[.,]\d+)?)\s*(?:tieng|gio|h)\b',
      ).firstMatch(norm);
      if (decMatch != null) {
        hours = double.tryParse(decMatch.group(1)!.replaceAll(',', '.'));
      }
    }

    if (hours == null || hours < 1.0 || hours > 16.0) return null;

    var quality = 4;
    if (norm.contains('ngon') || norm.contains('sau') || norm.contains('tuyet')) {
      quality = 5;
    } else if (norm.contains('kem') ||
        norm.contains('met') ||
        norm.contains('tran troc') ||
        norm.contains('thuc giua')) {
      quality = 2;
    } else if (hours < 5.5) {
      quality = 3;
    }
    return (double.parse(hours.toStringAsFixed(1)), quality);
  }

  static double? _extractWeightKg(String norm) {
    // Avoid confusing gym barbell weights ("day nguc 60kg", "squat 80 kg")
    if (norm.contains('ta') ||
        norm.contains('bench') ||
        norm.contains('squat') ||
        norm.contains('deadlift') ||
        norm.contains('1rm')) {
      return null;
    }
    final hasWeightCue = norm.contains('can nang') ||
        norm.contains('can duoc') ||
        norm.contains('nay can') ||
        norm.contains('can la') ||
        norm.contains('toi nang') ||
        norm.contains('nang ');
    if (!hasWeightCue) return null;

    final match = RegExp(r'(\d{2,3}(?:[.,]\d+)?)\s*(?:kg|ky|can)\b').firstMatch(norm);
    if (match == null) return null;
    final val = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (val == null || val < 25 || val > 220) return null;
    return val;
  }

  static (String, int)? _extractWorkout(String norm) {
    final hasPastCue = norm.contains('vua') ||
        norm.contains('moi') ||
        norm.contains('xong') ||
        norm.contains('duoc') ||
        norm.contains('hom nay') ||
        norm.contains('sang nay') ||
        norm.contains('chieu nay') ||
        norm.contains('toi nay') ||
        norm.contains('ghi');
    if (!hasPastCue) return null;

    const activityMap = <String, String>{
      'chay bo': 'Chạy bộ',
      'chay': 'Chạy bộ',
      'di bo': 'Chạy bộ',
      'dap xe': 'Đạp xe',
      'hiit': 'HIIT',
      'tabata': 'HIIT',
      'gym': 'Gym',
      'tap ta': 'Gym',
      'yoga': 'Yoga',
      'gian co': 'Yoga',
      'boi': 'Khác',
      'da bong': 'Khác',
      'cau long': 'Khác',
    };

    String? matchedActivity;
    for (final entry in activityMap.entries) {
      if (norm.contains(entry.key)) {
        matchedActivity = entry.value;
        break;
      }
    }
    if (matchedActivity == null) return null;

    final minMatch =
        RegExp(r'(\d{1,3})\s*(?:phut|p\b|min)').firstMatch(norm);
    if (minMatch != null) {
      final mins = int.tryParse(minMatch.group(1)!);
      if (mins != null && mins >= 5 && mins <= 300) {
        return (matchedActivity, mins);
      }
    }
    final hrMatch = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:tieng|gio|h)\b').firstMatch(norm);
    if (hrMatch != null && !norm.contains('ngu')) {
      final hrs = double.tryParse(hrMatch.group(1)!.replaceAll(',', '.'));
      if (hrs != null && hrs >= 0.25 && hrs <= 4) {
        return (matchedActivity, (hrs * 60).round());
      }
    }
    return null;
  }

  static List<({FoodCatalogItem item, double multiplier})> _extractFoods(
    String norm,
  ) {
    final hasEatCue = norm.contains('an ') ||
        norm.contains('vua an') ||
        norm.contains('moi an') ||
        norm.contains('bua sang') ||
        norm.contains('bua trua') ||
        norm.contains('bua toi') ||
        norm.contains('sang nay') ||
        norm.contains('trua nay') ||
        norm.contains('toi nay') ||
        norm.contains('ghi ') ||
        norm.contains('them ') ||
        norm.contains('uong tra sua') ||
        norm.contains('uong ca phe') ||
        norm.contains('uong sua');
    if (!hasEatCue) return const [];

    // Sort catalog items by normalized name length descending to match specific dishes first
    final matches = matchFoodsInText(norm, maxItems: 3);
    return matches;
  }

  /// Matches Vietnamese dishes mentioned in [rawText] against all 63 items in
  /// [VietnameseFoodCatalog], supporting full names, catalog IDs (e.g. `pho bo`),
  /// and common short everyday Vietnamese dish names (e.g. `bún bò`, `cơm tấm`,
  /// `mì quảng`, `ức gà`, `trứng luộc`), longest-match first without overlaps.
  static List<({FoodCatalogItem item, double multiplier})> matchFoodsInText(
    String rawText, {
    int maxItems = 3,
  }) {
    final norm = _normalize(rawText);

    // Build (needle, item) pairs sorted by needle length descending
    final pairs = <({String needle, FoodCatalogItem item})>[];
    for (final item in VietnameseFoodCatalog.items) {
      final seenForItem = <String>{};
      void addNeedle(String raw) {
        final n = _normalize(raw).trim();
        if (n.length >= 4 && seenForItem.add(n)) {
          pairs.add((needle: n, item: item));
        }
      }

      addNeedle(item.name);
      if (item.name.contains('(')) {
        addNeedle(item.name.split('(').first);
      }
      addNeedle(item.id.replaceAll('_', ' '));

      // Also add first 2 words for natural short names (e.g. "bún bò", "cơm tấm", "trứng luộc")
      final words = _normalize(item.name)
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();
      if (words.length >= 3) {
        final short2 = '${words[0]} ${words[1]}';
        // Avoid overly generic 2-word collisions like "com ga" matching wrong dish unless exact
        if (short2.length >= 5) {
          addNeedle(short2);
        }
      }
    }

    pairs.sort((a, b) => b.needle.length.compareTo(a.needle.length));

    final results = <({FoodCatalogItem item, double multiplier})>[];
    final usedItemIds = <String>{};
    final matchedSpans = <(int, int)>[];

    for (final p in pairs) {
      if (usedItemIds.contains(p.item.id)) continue;
      final idx = norm.indexOf(p.needle);
      if (idx < 0) continue;
      final end = idx + p.needle.length;
      final overlaps = matchedSpans.any((s) => !(end <= s.$1 || idx >= s.$2));
      if (overlaps) continue;

      final mult = _detectMultiplierBefore(norm, idx);
      usedItemIds.add(p.item.id);
      matchedSpans.add((idx, end));
      results.add((item: p.item, multiplier: mult));
      if (results.length >= maxItems) break;
    }
    return results;
  }

  static double _detectMultiplierBefore(String norm, int matchStart) {
    final prefixStart = (matchStart - 22).clamp(0, matchStart);
    final prefix = norm.substring(prefixStart, matchStart);
    if (prefix.contains('nua ')) return 0.5;
    final m = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:to|bat|dia|phan|qua|cai|o|ly|coc|hop|goi|mieng|cuon|xien)?\s*$',
    ).firstMatch(prefix);
    if (m != null) {
      final val = double.tryParse(m.group(1)!.replaceAll(',', '.'));
      if (val != null && val >= 0.25 && val <= 6.0) return val;
    }
    return 1.0;
  }

  static ({String name, int calories, double proteinG, double carbsG, double fatG})?
      _extractCustomCalorieMeal(String original, String norm) {
    if (!norm.contains('kcal') && !norm.contains('calo')) return null;
    final calMatch = RegExp(r'(\d{2,4})\s*(?:kcal|calo)').firstMatch(norm);
    if (calMatch == null) return null;
    final kcal = int.tryParse(calMatch.group(1)!);
    if (kcal == null || kcal < 30 || kcal > 3000) return null;

    // Rough balanced macro estimate if user only gave calories
    final proteinG = double.parse(((kcal * 0.22) / 4).toStringAsFixed(1));
    final carbsG = double.parse(((kcal * 0.50) / 4).toStringAsFixed(1));
    final fatG = double.parse(((kcal * 0.28) / 9).toStringAsFixed(1));
    final cleaned = original
        .replaceAll(RegExp(r'\d+\s*(?:kcal|calo)', caseSensitive: false), '')
        .replaceAll(
          RegExp(r'^(vừa|mới|đã|ghi|thêm|ăn|trưa nay|sáng nay|tối nay)\s+',
              caseSensitive: false),
          '',
        )
        .trim();
    final name = cleaned.length >= 2 && cleaned.length <= 48
        ? cleaned[0].toUpperCase() + cleaned.substring(1)
        : 'Bữa ăn ghi nhanh';
    return (
      name: name,
      calories: kcal,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
    );
  }

  static String _formatMult(double m) =>
      m == m.roundToDouble() ? '${m.round()}' : m.toStringAsFixed(1);

  static String _normalize(String input) {
    const withDiacritics =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const without =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    var s = input.toLowerCase();
    for (var i = 0; i < withDiacritics.length; i++) {
      s = s.replaceAll(withDiacritics[i], without[i]);
    }
    return s;
  }
}
