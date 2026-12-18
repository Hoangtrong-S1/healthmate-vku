import 'dart:convert';

import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_score_engine.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/natural_log_parser.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class CoachReplyDraft {
  const CoachReplyDraft({
    required this.title,
    required this.text,
    this.metrics = const [],
    this.cards = const [],
    this.actions = const [],
    this.followUps = const [],
  });

  final String title;
  final String text;
  final List<CoachMetricChip> metrics;
  final List<CoachCardItem> cards;
  final List<CoachAction> actions;
  final List<String> followUps;
}

/// Deep grounded On-Device Health, Nutrition & Gym Expert Analyzer.
/// Works 100% offline with diacritic-insensitive intent routing and real
/// catalog-backed recommendations (Vietnamese foods & Gym split templates).
class HealthCoachAnalyzer {
  const HealthCoachAnalyzer._();

  static CoachReplyDraft analyze({
    required String prompt,
    required HealthSnapshot snapshot,
    required CoachMode mode,
    String? cloudSkipReason,
  }) {
    final norm = _normalize(prompt);
    final score = HealthScoreEngine.evaluate(snapshot);

    // 0. Medical safety guardrail
    if (_matchesAny(norm, const [
      'thuoc',
      'dau tim',
      'kho tho',
      'benh ly',
      'chan doan',
      'ke don',
      'sot cao',
      'ngat',
      'ung thu',
      'tieu duong',
    ])) {
      return const CoachReplyDraft(
        title: 'Lưu ý an toàn y khoa',
        text:
            'Mình là **HealthMate Coach** hỗ trợ thói quen sống, dinh dưỡng và tập luyện — **không thể chẩn đoán bệnh hay kê đơn thuốc** thay bác sĩ.\n\n'
            '• Nếu bạn có dấu hiệu bất thường (đau ngực, khó thở, sốt cao, chấn thương nặng), hãy đi khám cơ sở y tế ngay.\n'
            '• Khi sức khỏe ổn định, mình luôn sẵn sàng giúp bạn xây lại lịch ngủ, ăn uống và phục hồi an toàn nhé.',
        followUps: [
          'Chấm điểm sức khỏe hôm nay',
          'Đánh giá giấc ngủ & mức độ sẵn sàng',
        ],
      );
    }

    // 0b. Natural-language quick log detection (e.g. "vừa uống 350ml nước và ăn 1 tô phở bò")
    final parsedLog = NaturalLogParser.tryParse(
      prompt: prompt,
      snapshot: snapshot,
    );
    if (parsedLog != null) return parsedLog;

    // 0c. Greeting & Assistant Capabilities
    if (_isGreetingOrHelp(norm)) {
      return _buildGreetingAndHelp(snapshot, score, cloudSkipReason);
    }

    // 0d. Compare 2+ specific dishes OR lookup exact nutrition of a specific dish
    final mentionedFoods = NaturalLogParser.matchFoodsInText(prompt, maxItems: 3);
    if (mentionedFoods.length >= 2 &&
        _matchesAny(norm, const [
          'so sanh',
          'hay',
          'vs',
          'tot hon',
          'nen an',
          'khac nhau',
          'it calo hon',
          'nhieu dam hon',
        ])) {
      return _buildFoodComparison(
        mentionedFoods.map((e) => e.item).toList(),
        snapshot,
      );
    }
    if (mentionedFoods.isNotEmpty &&
        _matchesAny(norm, const [
          'bao nhieu',
          'calo',
          'dam',
          'protein',
          'beo',
          'map',
          'carb',
          'tinh bot',
          'chat beo',
          'dinh duong',
          'co tot',
          'an duoc khong',
          'giam can',
          'tang co',
        ])) {
      return _buildSingleFoodLookup(mentionedFoods.first.item, snapshot);
    }

    // 0e. Specific exercise technique guide from WorkoutCatalog (40+ exercises)
    final matchedExercise = _matchExerciseInPrompt(norm);
    if (matchedExercise != null) {
      return _buildExerciseTechniqueGuide(matchedExercise, snapshot);
    }

    // 1. DOMS / muscle soreness / recovery / stretching (check before "sau tap" nutrition)
    if (_matchesAny(norm, const [
      'dau moi',
      'nhuc co',
      'doms',
      'gian co',
      'cang co',
      'phuc hoi co',
      'chan thuong nhe',
    ])) {
      return _buildSorenessAndRecovery(snapshot, score);
    }

    // 2. Pre / Post workout nutrition
    if (_matchesAny(norm, const [
      'truoc tap',
      'sau tap',
      'truoc va sau',
      'pre workout',
      'post workout',
      'an gi truoc',
    ])) {
      return _buildWorkoutNutrition(snapshot);
    }

    // 3. Progressive overload / PR / gym volume
    if (_matchesAny(norm, const [
      'progressive',
      'tang ta',
      'pr',
      'ky luc',
      'volume',
      'tien do ta',
      '1rm',
    ])) {
      return _buildOverloadAndPrAdvice(snapshot, score);
    }

    // 4. What gym workout to do today / split / routine
    if (_matchesAny(norm, const [
      'tap buoi',
      'tap gym',
      'tap gi',
      'lich tap',
      'giao an',
      'nhom co',
      'ppl',
      'push',
      'pull',
      'leg',
      'gym',
      'workout',
    ])) {
      return _buildGymWorkoutRecommendation(snapshot, score);
    }

    // 5. Protein & Macro check
    if (_matchesAny(norm, const [
      'dam',
      'protein',
      'macro',
      'carb',
      'tinh bot',
      'chat beo',
      'gia re',
      'sinh vien',
    ])) {
      return _buildMacroAndProteinAdvice(snapshot);
    }

    // 6. Cutting / Bulking / Weight roadmap vs direct BMI/BMR/TDEE calculation
    if (_matchesAny(norm, const [
      'giam mo',
      'giam can',
      'tang co',
      'tang can',
      'lo trinh',
      'cutting',
      'bulking',
    ])) {
      return _buildBodyGoalRoadmap(snapshot);
    }
    if (_matchesAny(norm, const ['bmi', 'bmr', 'tdee', 'chi so co the'])) {
      return _buildBodyMetricsBreakdown(snapshot);
    }

    // 7. Meal recommendation / calorie budget / over calories
    if (_matchesAny(norm, const [
      'bua',
      'an gi',
      'thuc don',
      'calo',
      'vuot calo',
      'dinh duong',
      'mon an',
      'bua toi',
      'bua trua',
      'bua sang',
    ])) {
      return _buildMealRecommendation(snapshot, norm);
    }

    // 8. 7-day trend analysis
    if (_matchesAny(norm, const [
      '7 ngay',
      'xu huong',
      'tuan qua',
      'tuan nay',
      'thong ke',
      'trung binh',
    ])) {
      return _buildWeeklyTrendAnalysis(snapshot, score);
    }

    // 9. Water / Hydration
    if (_matchesAny(norm, const ['nuoc', 'water', 'khat', 'uong'])) {
      return _buildWaterAdvice(snapshot);
    }

    // 10. Sleep & Readiness
    if (_matchesAny(norm, const [
      'ngu',
      'sleep',
      'san sang',
      'readiness',
      'met',
      'buon ngu',
      'thuc khuya',
    ])) {
      return _buildSleepReadinessAdvice(snapshot, score);
    }

    // 11. Explicit holistic health summary / priority requests
    if (_matchesAny(norm, const [
      'cham diem',
      'tong quan',
      'suc khoe',
      'uu tien',
      'bao cao',
      'danh gia',
      'the trang',
      'nen lam gi',
    ])) {
      return _buildHolisticScoreReport(snapshot, score);
    }

    // 12. Honest, transparent clarification for open-ended questions when Offline
    // (NEVER misroute unknown questions into a generic meal suggestion!)
    return _buildHonestOfflineClarification(
      prompt: prompt,
      snapshot: snapshot,
      mode: mode,
      cloudSkipReason: cloudSkipReason,
    );
  }

  /// Builds smart cards, metrics, actions, and follow-ups grounded in BOTH
  /// the user prompt and the actual Cloud LLM [replyText] (including optional
  /// `[[ACTIONS:{...}]]` structured JSON emitted by the Edge Function).
  static ({
    String cleanReply,
    List<CoachMetricChip> metrics,
    List<CoachCardItem> cards,
    List<CoachAction> actions,
    List<String> followUps,
  }) inferSupplements({
    required String prompt,
    required HealthSnapshot snapshot,
    required CoachMode mode,
    String? replyText,
  }) {
    var cleanReply = (replyText ?? '').trim();
    final extractedFollowUps = <String>[];
    final extractedActions = <CoachAction>[];

    // 1. Extract optional structured [[ACTIONS:{...}]] tag from Cloud LLM reply
    final tagMatch =
        RegExp(r'\[\[ACTIONS:(\{[\s\S]*?\})\]\]').firstMatch(cleanReply);
    if (tagMatch != null) {
      cleanReply = cleanReply.replaceFirst(tagMatch.group(0)!, '').trim();
      try {
        final decoded = jsonDecode(tagMatch.group(1)!);
        if (decoded is Map) {
          final rawF = decoded['followUps'];
          if (rawF is List) {
            for (final item in rawF.take(3)) {
              final s = item.toString().trim();
              if (s.isNotEmpty) extractedFollowUps.add(s);
            }
          }
          final rawA = decoded['actions'];
          if (rawA is List) {
            for (final item in rawA.take(3)) {
              if (item is Map) {
                final a = CoachAction.fromJson(Map<String, dynamic>.from(item));
                if (a.label.isNotEmpty) extractedActions.add(a);
              }
            }
          }
        }
      } catch (_) {}
    }

    // 2. Build visual cards from Cloud tool-calling actions (including custom meals!)
    final replyCards = <CoachCardItem>[];
    final replyActions = <CoachAction>[...extractedActions];

    for (final act in extractedActions) {
      if (act.type == CoachActionType.addCustomMeal && act.payload.isNotEmpty) {
        try {
          final m = jsonDecode(act.payload);
          if (m is Map) {
            final name = (m['name'] as String?)?.trim() ?? act.label;
            final cal = ((m['calories'] as num?) ?? 0).round();
            final p = ((m['proteinG'] as num?) ?? 0).round();
            final c = ((m['carbsG'] as num?) ?? 0).round();
            final f = ((m['fatG'] as num?) ?? 0).round();
            replyCards.add(
              CoachCardItem(
                title: name,
                subtitle: 'Đạm ${p}g · Carb ${c}g · Fat ${f}g',
                badge: '$cal kcal',
                kind: 'food',
                action: act,
              ),
            );
          }
        } catch (_) {}
      }
    }

    // 3. Match Vietnamese foods & Gym templates actually mentioned in the LLM reply
    if (cleanReply.isNotEmpty && replyCards.isEmpty) {
      final matchedFoods =
          NaturalLogParser.matchFoodsInText(cleanReply, maxItems: 2);
      for (final m in matchedFoods) {
        final food = m.item;
        final act = CoachAction(
          type: CoachActionType.addFood,
          label: '+ Thêm ${food.name}',
          payload: food.id,
        );
        replyCards.add(
          CoachCardItem(
            title: food.name,
            subtitle:
                '${food.servingLabel} · Đạm ${food.proteinG.round()}g · Carb ${food.carbsG.round()}g · Fat ${food.fatG.round()}g',
            badge: '${food.calories} kcal',
            kind: 'food',
            action: act,
          ),
        );
        if (!replyActions.any((a) => a.payload == food.id)) {
          replyActions.add(act);
        }
      }

      if (replyCards.isEmpty) {
        final normReply = _normalize(cleanReply);
        for (final tmpl in WorkoutCatalog.defaultGymTemplates) {
          final shortTitle = _normalize(tmpl.title.split('—').first.trim());
          if (normReply.contains(shortTitle)) {
            final act = CoachAction(
              type: CoachActionType.startGymTemplate,
              label: 'Bắt đầu ${tmpl.title.split('—').first.trim()}',
              payload: tmpl.id,
            );
            replyCards.add(
              CoachCardItem(
                title: tmpl.title,
                subtitle: '${tmpl.exerciseIds.length} bài tập chuẩn Gym Pro',
                badge: tmpl.splitTag,
                kind: 'workout',
                action: act,
              ),
            );
            if (!replyActions.any((a) => a.payload == tmpl.id)) {
              replyActions.add(act);
            }
            break;
          }
        }
      }
    }

    final draft = analyze(prompt: prompt, snapshot: snapshot, mode: mode);
    final isClarificationFallback = draft.title.contains('Chế độ Offline');
    return (
      cleanReply: cleanReply,
      metrics: isClarificationFallback ? const [] : draft.metrics,
      cards: replyCards.isNotEmpty
          ? replyCards
          : (isClarificationFallback ? const [] : draft.cards),
      actions: replyActions.isNotEmpty
          ? replyActions
          : (isClarificationFallback ? const [] : draft.actions),
      followUps:
          extractedFollowUps.isNotEmpty ? extractedFollowUps : draft.followUps,
    );
  }

  static CoachReplyDraft _buildHolisticScoreReport(
    HealthSnapshot s,
    HealthScoreReport r,
  ) {
    final waterLeft = (s.waterGoalMl - s.waterMl).clamp(0, s.waterGoalMl);
    final kcalLeft = s.calorieGoal - s.caloriesIntake;
    final proteinLeft = (s.proteinGoalG - s.proteinG).round();

    final lines = <String>[
      'Chào **${s.fullName}**, điểm sức khỏe hôm nay của bạn đạt **${r.totalScore}/100** (${r.readinessLabel}):',
      '• **Nước uống (${r.waterScore}/25):** ${s.waterMl}/${s.waterGoalMl} ml${waterLeft > 0 ? " — còn thiếu $waterLeft ml." : " — đã đạt mục tiêu!"}',
      '• **Giấc ngủ (${r.sleepScore}/25):** ${s.sleepHours.toStringAsFixed(1)}/${s.sleepGoalHours.toStringAsFixed(1)} giờ.',
      '• **Dinh dưỡng (${r.nutritionScore}/25):** ${s.caloriesIntake}/${s.calorieGoal} kcal · Đạm ${s.proteinG.round()}/${s.proteinGoalG}g${kcalLeft > 0 ? " (còn $kcalLeft kcal)" : " (vượt ${kcalLeft.abs()} kcal)"}.',
      '• **Tập luyện (${r.workoutScore}/25):** ${s.workoutMinutes} phút hôm nay · ${s.weeklyWorkoutsCount} buổi tuần này.',
      '',
      '**Ưu tiên ngay lúc này:** ${r.topAlert}',
    ];

    final actions = <CoachAction>[];
    if (waterLeft > 0) {
      actions.add(
        const CoachAction(
          type: CoachActionType.addWater,
          label: '+250 ml nước ngay',
          payload: '250',
        ),
      );
    }
    if (proteinLeft >= 25 && kcalLeft >= 200) {
      final pick = _pickBestFood(kcalBudget: kcalLeft, highProtein: true);
      if (pick != null) {
        actions.add(
          CoachAction(
            type: CoachActionType.addFood,
            label: 'Thêm ${pick.name}',
            payload: pick.id,
          ),
        );
      }
    }
    if (s.workoutMinutes == 0) {
      final tmpl = _templateById(r.recommendedTemplateId);
      actions.add(
        CoachAction(
          type: CoachActionType.startGymTemplate,
          label: 'Tập ${tmpl.splitTag}: ${tmpl.title.split('—').first.trim()}',
          payload: tmpl.id,
        ),
      );
    }

    return CoachReplyDraft(
      title: 'Báo cáo Sức khỏe · ${r.totalScore}/100 điểm',
      text: lines.join('\n'),
      metrics: [
        CoachMetricChip(
          label: 'Điểm hôm nay',
          value: '${r.totalScore}/100',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Sẵn sàng', value: r.readinessLabel),
        CoachMetricChip(label: 'BMI', value: s.bmi.toStringAsFixed(1)),
      ],
      actions: actions.take(2).toList(),
      followUps: const [
        'Hôm nay tôi nên tập buổi Gym nào?',
        'Gợi ý bữa ăn tiếp theo hợp Calo',
        'Xu hướng 7 ngày qua của tôi',
      ],
    );
  }

  static CoachReplyDraft _buildGymWorkoutRecommendation(
    HealthSnapshot s,
    HealthScoreReport r,
  ) {
    final tmpl = _templateById(r.recommendedTemplateId);
    final exNames = tmpl.exerciseIds
        .take(4)
        .map((id) => WorkoutCatalog.byId(id).name.split('(').first.trim())
        .join(' · ');

    final underText = s.undertrainedMuscles.isEmpty
        ? 'Các nhóm cơ tuần này đang phân bổ khá đều'
        : 'Nhóm cơ ít tập tuần này: **${s.undertrainedMuscles.take(3).join(', ')}**';

    final intensityNote = switch (r.readinessLevel) {
      'recover' =>
        '⚠️ Giấc ngủ hiện thấp (${s.sleepHours.toStringAsFixed(1)}h): nên giảm 10–15% tạ, tập kỹ thuật chuẩn (RPE 7) và kéo giãn cuối buổi.',
      'high' =>
        '🔥 Mức sẵn sàng cao! Bạn có thể đẩy set chính gần ngưỡng RPE 8.5–9 và thử tăng **+2.5 kg** ở bài Compound đầu buổi.',
      _ =>
        '💪 Mức sẵn sàng ổn định: bám sát mức tạ buổi trước trong cột **Lần trước** và cố gắng thêm **+1–2 rep** ở 2 hiệp cuối.',
    };

    return CoachReplyDraft(
      title: 'Giáo án Gym gợi ý hôm nay',
      text: '$underText.\n\n'
          '👉 Gợi ý tối ưu: **${tmpl.title}** (${tmpl.exerciseIds.length} bài)\n'
          '• Bài chính: $exNames\n'
          '• $intensityNote\n'
          '• Nghỉ giữa hiệp: **90–120s** cho bài nặng (Squat/Bench/Row), **60s** cho bài cô lập.',
      metrics: [
        CoachMetricChip(
          label: 'Lịch gợi ý',
          value: tmpl.title.split('—').first.trim(),
          isHighlight: true,
        ),
        CoachMetricChip(
          label: 'Tuần này',
          value: '${s.weeklyWorkoutsCount} buổi',
        ),
        CoachMetricChip(
          label: 'Sẵn sàng',
          value: r.readinessLabel,
        ),
      ],
      cards: [
        CoachCardItem(
          title: tmpl.title,
          subtitle: '${tmpl.exerciseIds.length} bài · $exNames',
          badge: tmpl.splitTag,
          kind: 'workout',
          action: CoachAction(
            type: CoachActionType.startGymTemplate,
            label: 'Bắt đầu ${tmpl.title.split('—').first.trim()} ngay',
            payload: tmpl.id,
          ),
        ),
      ],
      actions: [
        CoachAction(
          type: CoachActionType.startGymTemplate,
          label: 'Bắt đầu ${tmpl.title.split('—').first.trim()} ngay',
          payload: tmpl.id,
        ),
        const CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Mở Tab Tập luyện',
          payload: '2',
        ),
      ],
      followUps: const [
        'Ăn gì trước và sau buổi tập Gym?',
        'Phân tích tiến độ tạ & PR của tôi',
        'Đau mỏi cơ sau tập Gym nên làm gì?',
      ],
    );
  }

  static CoachReplyDraft _buildOverloadAndPrAdvice(
    HealthSnapshot s,
    HealthScoreReport r,
  ) {
    final volStr = s.weeklyGymVolumeKg >= 1000
        ? '${(s.weeklyGymVolumeKg / 1000).toStringAsFixed(1)} tấn'
        : '${s.weeklyGymVolumeKg.round()} kg';
    final prLine = s.bestPrSummary != null
        ? '• **Kỷ lục nổi bật (1RM ước tính):** ${s.bestPrSummary}'
        : '• Bạn chưa có lịch sử set tạ Gym — hãy hoàn thành 1 buổi trong tab **Gym** để app tự tính 1RM & PR nhé!';

    return CoachReplyDraft(
      title: 'Chiến lược Progressive Overload & PR',
      text: 'Tổng khối lượng tạ (Volume) gần đây: **$volStr** (${s.weeklyWorkoutsCount} buổi/tuần).\n'
          '$prLine\n\n'
          '**Quy tắc tăng tiến an toàn (Double Progression):**\n'
          '1. Chọn khung rep mục tiêu (ví dụ **8–12 rep**).\n'
          '2. Khi bạn hoàn thành đủ **12 rep** ở tất cả set chính với form chuẩn → buổi sau tăng **+2.5 kg** (tay/vai) hoặc **+5 kg** (Squat/Deadlift) và quay lại 8 rep.\n'
          '3. Sau 6–8 tuần tập nặng liên tục, dành 1 tuần **Deload** (giảm 30% tạ) để khớp & hệ thần kinh hồi phục.',
      metrics: [
        CoachMetricChip(label: 'Volume tuần', value: volStr, isHighlight: true),
        CoachMetricChip(label: 'Số buổi', value: '${s.weeklyWorkoutsCount}'),
        CoachMetricChip(label: 'Sẵn sàng', value: r.readinessLabel),
      ],
      actions: [
        CoachAction(
          type: CoachActionType.startGymTemplate,
          label: 'Vào buổi tập phá PR',
          payload: r.recommendedTemplateId,
        ),
      ],
      followUps: const [
        'Hôm nay tôi nên tập buổi Gym nào?',
        'Kiểm tra lượng Đạm & Macro hôm nay',
      ],
    );
  }

  static CoachReplyDraft _buildMealRecommendation(
    HealthSnapshot s,
    String normPrompt,
  ) {
    final kcalLeft = s.calorieGoal - s.caloriesIntake;
    final proteinLeft = (s.proteinGoalG - s.proteinG).round().clamp(0, 250);

    if (normPrompt.contains('vuot') || kcalLeft <= 50) {
      final over = kcalLeft.abs();
      return CoachReplyDraft(
        title: 'Xử lý khi chạm / vượt mục tiêu Calo',
        text: kcalLeft <= 0
            ? 'Hôm nay bạn đã nạp **${s.caloriesIntake}/${s.calorieGoal} kcal** (vượt khoảng **$over kcal**). Đừng nhịn ăn bù khắc nghiệt ngày mai!\n\n'
                '• **Tối nay:** Nếu đói, chỉ ăn nhẹ rau luộc, dưa leo hoặc 1 hộp sữa chua không đường (~90 kcal) + uống thêm nước.\n'
                '• **Vận động nhẹ:** Đi bộ nhanh 20–30 phút giúp tiêu hóa tốt hơn và đốt thêm ~120–160 kcal.\n'
                '• **Ngày mai:** Quay lại đúng ngân sách **${s.calorieGoal} kcal** bình thường.'
            : 'Bạn chỉ còn khoảng **$kcalLeft kcal** hôm nay — ưu tiên uống nước lọc hoặc trà không đường và ngủ sớm nhé.',
        metrics: [
          CoachMetricChip(
            label: 'Đã nạp',
            value: '${s.caloriesIntake} kcal',
            isHighlight: true,
          ),
          CoachMetricChip(label: 'Mục tiêu', value: '${s.calorieGoal} kcal'),
        ],
        actions: const [
          CoachAction(
            type: CoachActionType.addWater,
            label: '+250 ml nước lọc',
            payload: '250',
          ),
          CoachAction(
            type: CoachActionType.jumpTab,
            label: 'Mở Tab Ăn uống',
            payload: '1',
          ),
        ],
        followUps: const [
          'Kiểm tra lượng Đạm & Macro hôm nay',
          'Đánh giá giấc ngủ & mức độ sẵn sàng',
        ],
      );
    }

    // Pick 2 real Vietnamese foods fitting remaining calories & protein need
    final targetMealKcal = kcalLeft.clamp(220, 700);
    final highProteinNeed = proteinLeft >= 25;
    final primary =
        _pickBestFood(kcalBudget: targetMealKcal, highProtein: highProteinNeed);
    final secondary = _pickBestFood(
      kcalBudget: (targetMealKcal * 0.75).round(),
      highProtein: !highProteinNeed,
      excludeId: primary?.id,
    );

    final suggestions = <String>[
      if (primary != null)
        '• **${primary.name}** (${primary.servingLabel}): **${primary.calories} kcal** · Đạm ${primary.proteinG.round()}g · Carb ${primary.carbsG.round()}g · Fat ${primary.fatG.round()}g',
      if (secondary != null)
        '• **${secondary.name}** (${secondary.servingLabel}): **${secondary.calories} kcal** · Đạm ${secondary.proteinG.round()}g · Carb ${secondary.carbsG.round()}g',
    ];

    return CoachReplyDraft(
      title: 'Gợi ý bữa ăn theo Calo còn lại',
      text: 'Mục tiêu **${s.goalModeLabel}** của bạn còn dư **$kcalLeft kcal** và cần thêm khoảng **${proteinLeft}g đạm** hôm nay.\n\n'
          '**2 lựa chọn vừa khít từ kho món Việt:**\n'
          '${suggestions.join('\n')}\n\n'
          '💡 Mẹo: Ăn rau xanh trước, đạm thứ hai rồi mới đến tinh bột để no lâu và ổn định đường huyết.',
      metrics: [
        CoachMetricChip(
          label: 'Calo còn',
          value: '$kcalLeft kcal',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Đạm thiếu', value: '${proteinLeft}g'),
        CoachMetricChip(label: 'Mục tiêu', value: s.goalModeLabel),
      ],
      cards: [
        if (primary != null)
          CoachCardItem(
            title: primary.name,
            subtitle:
                '${primary.servingLabel} · Đạm ${primary.proteinG.round()}g · Carb ${primary.carbsG.round()}g · Fat ${primary.fatG.round()}g',
            badge: '${primary.calories} kcal',
            kind: 'food',
            action: CoachAction(
              type: CoachActionType.addFood,
              label: '+ Thêm ${primary.name}',
              payload: primary.id,
            ),
          ),
        if (secondary != null)
          CoachCardItem(
            title: secondary.name,
            subtitle:
                '${secondary.servingLabel} · Đạm ${secondary.proteinG.round()}g · Carb ${secondary.carbsG.round()}g',
            badge: '${secondary.calories} kcal',
            kind: 'food',
            action: CoachAction(
              type: CoachActionType.addFood,
              label: '+ Thêm ${secondary.name}',
              payload: secondary.id,
            ),
          ),
      ],
      actions: [
        if (primary != null)
          CoachAction(
            type: CoachActionType.addFood,
            label: '+ Thêm ${primary.name}',
            payload: primary.id,
          ),
        if (secondary != null)
          CoachAction(
            type: CoachActionType.addFood,
            label: '+ Thêm ${secondary.name}',
            payload: secondary.id,
          ),
      ],
      followUps: const [
        'Kiểm tra lượng Đạm & Macro hôm nay',
        'Thực đơn sinh viên đủ đạm giá rẻ',
        'Ăn gì trước và sau buổi tập Gym?',
      ],
    );
  }

  static CoachReplyDraft _buildMacroAndProteinAdvice(HealthSnapshot s) {
    final proteinLeft = (s.proteinGoalG - s.proteinG).round();
    final carbsLeft = (s.carbsGoalG - s.carbsG).round();
    final fatLeft = (s.fatGoalG - s.fatG).round();
    final proteinPerKg =
        s.weightKg > 0 ? (s.proteinGoalG / s.weightKg).toStringAsFixed(1) : '1.8';

    final budgetFoods = VietnameseFoodCatalog.items
        .where((f) => f.proteinG >= 14 && f.calories <= 450)
        .take(3)
        .toList();

    final foodLines = budgetFoods
        .map(
          (f) =>
              '• **${f.name}**: ${f.proteinG.round()}g đạm / ${f.calories} kcal (${f.servingLabel})',
        )
        .join('\n');

    return CoachReplyDraft(
      title: 'Phân tích Macro & Nguồn Đạm sinh viên',
      text: 'Tỷ lệ Macro hôm nay của **${s.fullName}** (~$proteinPerKg g đạm/kg cân nặng):\n'
          '• **Đạm (Protein):** ${s.proteinG.round()}/${s.proteinGoalG}g ${proteinLeft > 0 ? "(còn thiếu ${proteinLeft}g)" : "(đạt chuẩn!)"}\n'
          '• **Tinh bột (Carbs):** ${s.carbsG.round()}/${s.carbsGoalG}g ${carbsLeft > 0 ? "(còn ${carbsLeft}g)" : "(đủ)"}\n'
          '• **Chất béo (Fat):** ${s.fatG.round()}/${s.fatGoalG}g ${fatLeft > 0 ? "(còn ${fatLeft}g)" : "(đủ)"}\n\n'
          '**Top nguồn đạm dễ tìm, tiết kiệm cho sinh viên:**\n$foodLines',
      metrics: [
        CoachMetricChip(
          label: 'Protein',
          value: '${s.proteinG.round()}/${s.proteinGoalG}g',
          isHighlight: true,
        ),
        CoachMetricChip(
          label: 'Carbs',
          value: '${s.carbsG.round()}/${s.carbsGoalG}g',
        ),
        CoachMetricChip(
          label: 'Fat',
          value: '${s.fatG.round()}/${s.fatGoalG}g',
        ),
      ],
      cards: budgetFoods.take(2).map((f) {
        return CoachCardItem(
          title: f.name,
          subtitle:
              '${f.servingLabel} · Đạm ${f.proteinG.round()}g · Carb ${f.carbsG.round()}g',
          badge: '${f.calories} kcal',
          kind: 'food',
          action: CoachAction(
            type: CoachActionType.addFood,
            label: '+ Thêm ${f.name}',
            payload: f.id,
          ),
        );
      }).toList(),
      actions: [
        if (budgetFoods.isNotEmpty)
          CoachAction(
            type: CoachActionType.addFood,
            label: '+ Thêm ${budgetFoods.first.name}',
            payload: budgetFoods.first.id,
          ),
        const CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Mở Tab Ăn uống',
          payload: '1',
        ),
      ],
      followUps: const [
        'Gợi ý bữa ăn tiếp theo hợp Calo',
        'Lộ trình giảm mỡ / tăng cơ cho tôi',
      ],
    );
  }

  static CoachReplyDraft _buildWorkoutNutrition(HealthSnapshot s) {
    final preFood = _foodById('chuoi_chin') ?? VietnameseFoodCatalog.items.first;
    final postFood =
        _foodById('uc_ga_luoc') ?? VietnameseFoodCatalog.items.first;

    return CoachReplyDraft(
      title: 'Dinh dưỡng Trước & Sau buổi tập Gym',
      text: 'Để tập sung và phục hồi cơ nhanh với cân nặng **${s.weightKg.toStringAsFixed(1)} kg**:\n\n'
          '• **Trước tập 45–60 phút (Nạp năng lượng nhanh):** 25–40g tinh bột dễ tiêu + ít béo (ví dụ: **1–2 quả chuối chín**, bánh mì trứng hoặc yến mạch).\n'
          '• **Trong buổi tập:** Uống **500–750 ml nước** chia từng ngụm nhỏ giữa các hiệp nghỉ.\n'
          '• **Sau tập trong vòng 2 giờ (Xây cơ):** Tối thiểu **25–35g đạm chất lượng cao** + tinh bột (ví dụ: **Cơm ức gà / Thịt nạc / Trứng luộc / Whey**).',
      metrics: const [
        CoachMetricChip(label: 'Trước tập', value: '30g Carb'),
        CoachMetricChip(label: 'Sau tập', value: '30g Đạm', isHighlight: true),
        CoachMetricChip(label: 'Trong tập', value: '+500 ml nước'),
      ],
      cards: [
        CoachCardItem(
          title: '${preFood.name} (Trước tập)',
          subtitle:
              '${preFood.servingLabel} · Carb ${preFood.carbsG.round()}g · Nạp năng lượng nhanh',
          badge: '${preFood.calories} kcal',
          kind: 'food',
          action: CoachAction(
            type: CoachActionType.addFood,
            label: '+ ${preFood.name} (Trước tập)',
            payload: preFood.id,
          ),
        ),
        CoachCardItem(
          title: '${postFood.name} (Sau tập)',
          subtitle:
              '${postFood.servingLabel} · Đạm ${postFood.proteinG.round()}g · Phục hồi cơ',
          badge: '${postFood.calories} kcal',
          kind: 'food',
          action: CoachAction(
            type: CoachActionType.addFood,
            label: '+ ${postFood.name} (Sau tập)',
            payload: postFood.id,
          ),
        ),
      ],
      actions: [
        CoachAction(
          type: CoachActionType.addFood,
          label: '+ ${preFood.name} (Trước tập)',
          payload: preFood.id,
        ),
        CoachAction(
          type: CoachActionType.addFood,
          label: '+ ${postFood.name} (Sau tập)',
          payload: postFood.id,
        ),
      ],
      followUps: const [
        'Hôm nay tôi nên tập buổi Gym nào?',
        'Tôi cần uống thêm bao nhiêu nước?',
      ],
    );
  }

  static CoachReplyDraft _buildBodyGoalRoadmap(HealthSnapshot s) {
    final idealMin = (18.5 * (s.heightCm / 100) * (s.heightCm / 100)).round();
    final idealMax = (22.9 * (s.heightCm / 100) * (s.heightCm / 100)).round();
    final proteinTarget = (s.weightKg * 1.8).round();

    final String strategy;
    if (s.bmi >= 23.0) {
      strategy =
          '**Chiến lược Giảm mỡ giữ cơ (Cut nhẹ):** Thâm hụt **300–500 kcal/ngày**, giữ đạm cao (**~${proteinTarget}g/ngày**), tập Gym 3–4 buổi + đi bộ 8.000 bước/ngày.';
    } else if (s.bmi < 18.5) {
      strategy =
          '**Chiến lược Tăng cân tăng cơ (Lean Bulk):** Dư nhẹ **+250–350 kcal/ngày**, tập trung bài Compound (Squat/Bench/Row), ngủ đủ **7.5–8h** để tổng hợp cơ.';
    } else {
      strategy =
          '**Chiến lược Body Recomposition (Giữ cân tăng cơ):** Ăn sát mức TDEE (**${s.calorieGoal} kcal**), giữ đạm **${proteinTarget}g/ngày** và tăng tiến tạ đều mỗi 1–2 tuần.';
    }

    return CoachReplyDraft(
      title: 'Lộ trình hình thể cá nhân hóa',
      text: 'Chỉ số hiện tại của **${s.fullName}**: **${s.weightKg.toStringAsFixed(1)} kg** · **${s.heightCm.round()} cm** · **BMI ${s.bmi.toStringAsFixed(1)}** (mức cân đối châu Á: $idealMin–$idealMax kg).\n\n'
          '$strategy\n'
          '• **Tốc độ an toàn:** Thay đổi **0.25–0.5 kg/tuần** — đo cân buổi sáng sau khi đi vệ sinh để theo dõi chuẩn nhất.',
      metrics: [
        CoachMetricChip(
          label: 'BMI',
          value: s.bmi.toStringAsFixed(1),
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Calo/ngày', value: '${s.calorieGoal} kcal'),
        CoachMetricChip(label: 'Đạm chuẩn', value: '~${proteinTarget}g'),
      ],
      actions: const [
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Chỉnh BMR / TDEE',
          payload: '1',
        ),
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Chọn giáo án Gym',
          payload: '2',
        ),
      ],
      followUps: const [
        'Gợi ý bữa ăn tiếp theo hợp Calo',
        'Hôm nay tôi nên tập buổi Gym nào?',
      ],
    );
  }

  static CoachReplyDraft _buildWaterAdvice(HealthSnapshot s) {
    final extraForWorkout = s.workoutMinutes > 0
        ? ((s.workoutMinutes / 30) * 350).round()
        : 0;
    final adjustedGoal = s.waterGoalMl + extraForWorkout;
    final left = (adjustedGoal - s.waterMl).clamp(0, adjustedGoal);

    return CoachReplyDraft(
      title: 'Kế hoạch bù nước hôm nay',
      text: left == 0
          ? 'Tuyệt vời **${s.fullName}**! Bạn đã uống **${s.waterMl} ml**, vượt mục tiêu **$adjustedGoal ml** hôm nay. Duy trì nhấp từng ngụm nhỏ cho đến trước giờ ngủ 1 tiếng nhé.'
          : 'Hôm nay bạn đã uống **${s.waterMl}/${s.waterGoalMl} ml**${extraForWorkout > 0 ? " (cộng thêm ~$extraForWorkout ml bù mồ hôi từ ${s.workoutMinutes} phút tập → tổng nên đạt **$adjustedGoal ml**)" : ""}.\n\n'
              '• Bạn còn thiếu **$left ml** (~**${(left / 250).ceil()} cốc 250 ml**).\n'
              '• Chia nhỏ uống 1 cốc mỗi 60–90 phút để cơ thể hấp thụ tốt nhất thay vì uống dồn 1 lần.',
      metrics: [
        CoachMetricChip(
          label: 'Đã uống',
          value: '${s.waterMl} ml',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Còn thiếu', value: '$left ml'),
        if (extraForWorkout > 0)
          CoachMetricChip(label: 'Bù tập', value: '+$extraForWorkout ml'),
      ],
      actions: const [
        CoachAction(
          type: CoachActionType.addWater,
          label: 'Ghi nhanh +250 ml',
          payload: '250',
        ),
        CoachAction(
          type: CoachActionType.addWater,
          label: 'Ghi nhanh +500 ml',
          payload: '500',
        ),
      ],
      followUps: const [
        'Đánh giá giấc ngủ & mức độ sẵn sàng',
        'Chấm điểm sức khỏe hôm nay',
      ],
    );
  }

  static CoachReplyDraft _buildSleepReadinessAdvice(
    HealthSnapshot s,
    HealthScoreReport r,
  ) {
    final diff = s.sleepGoalHours - s.sleepHours;
    final avgText = s.avgSleep7dHours > 0
        ? 'Trung bình 7 ngày: **${s.avgSleep7dHours.toStringAsFixed(1)} giờ/đêm**.'
        : 'Chưa có đủ dữ liệu 7 ngày để tính trung bình.';

    final String detail;
    if (s.sleepHours == 0) {
      detail =
          'Hôm nay bạn chưa ghi nhận giấc ngủ. Hãy ghi giờ ngủ trên trang **Hôm nay** để AI đánh giá chính xác mức phục hồi cơ bắp nhé.';
    } else if (diff <= 0) {
      detail =
          'Tuyệt vời! Bạn đã ngủ **${s.sleepHours.toStringAsFixed(1)} giờ** (đạt mục tiêu ${s.sleepGoalHours.toStringAsFixed(1)}h). Hormone tăng trưởng (GH) phục hồi cơ tối ưu nhất ở giai đoạn ngủ sâu — hãy giữ khung giờ ngủ cố định này!';
    } else {
      detail =
          'Bạn ngủ **${s.sleepHours.toStringAsFixed(1)} giờ** (thiếu **${diff.toStringAsFixed(1)}h** so với mục tiêu). Thiếu ngủ làm giảm sức mạnh tạ tới 10–15% và tăng cảm giác thèm ngọt.\n'
          '• **Tối nay:** Tắt ánh sáng xanh trước khi ngủ 45 phút, tránh caffeine sau 15h00 và đi ngủ sớm hơn 30 phút.';
    }

    return CoachReplyDraft(
      title: 'Phân tích Giấc ngủ & Phục hồi',
      text: '$detail\n\n• $avgText\n• **Mức độ sẵn sàng hôm nay:** ${r.readinessLabel}.',
      metrics: [
        CoachMetricChip(
          label: 'Giấc ngủ',
          value: '${s.sleepHours.toStringAsFixed(1)}h',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Sẵn sàng', value: r.readinessLabel),
        if (s.avgSleep7dHours > 0)
          CoachMetricChip(
            label: 'TB 7 ngày',
            value: '${s.avgSleep7dHours.toStringAsFixed(1)}h',
          ),
      ],
      actions: const [
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Cập nhật giấc ngủ',
          payload: '0',
        ),
      ],
      followUps: const [
        'Đau mỏi cơ sau tập Gym nên làm gì?',
        'Hôm nay tôi nên tập buổi Gym nào?',
      ],
    );
  }

  static CoachReplyDraft _buildSorenessAndRecovery(
    HealthSnapshot s,
    HealthScoreReport r,
  ) {
    return CoachReplyDraft(
      title: 'Phục hồi & Xử lý đau mỏi cơ (DOMS)',
      text: 'Đau mỏi cơ âm ỉ 24–48 giờ sau buổi tập Gym nặng là phản ứng bình thường khi sợi cơ đang tái tạo khỏe hơn:\n\n'
          '• **Phục hồi chủ động:** Đi bộ nhẹ 15 phút hoặc giãn cơ tĩnh 8–10 phút giúp tăng tuần hoàn máu thải axit lactic.\n'
          '• **Bổ sung Đạm + Nước:** Đảm bảo đủ **${s.proteinGoalG}g đạm** và **${s.waterGoalMl} ml nước** hôm nay.\n'
          '• **Xoay nhóm cơ thông minh:** Nếu ngực/vai đang mỏi, hôm nay chuyển sang nhóm cơ khác (ví dụ **Chân** hoặc **Lưng**) để nhóm cơ cũ nghỉ đủ 48–72 giờ.',
      metrics: [
        CoachMetricChip(
          label: 'Mục tiêu đạm',
          value: '${s.proteinGoalG}g',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Sẵn sàng', value: r.readinessLabel),
      ],
      actions: [
        const CoachAction(
          type: CoachActionType.addWater,
          label: '+250 ml bù nước',
          payload: '250',
        ),
        CoachAction(
          type: CoachActionType.startGymTemplate,
          label: 'Đổi sang nhóm cơ khác',
          payload: r.recommendedTemplateId,
        ),
      ],
      followUps: const [
        'Đánh giá giấc ngủ & mức độ sẵn sàng',
        'Kiểm tra lượng Đạm & Macro hôm nay',
      ],
    );
  }

  static CoachReplyDraft _buildWeeklyTrendAnalysis(
    HealthSnapshot s,
    HealthScoreReport r,
  ) {
    final waterStatus = s.avgWater7dMl >= s.waterGoalMl * 0.85
        ? 'Rất ổn định ✅'
        : 'Cần uống đều hơn ⚠️';
    final sleepStatus = s.avgSleep7dHours >= s.sleepGoalHours - 0.5
        ? 'Đạt chuẩn phục hồi ✅'
        : 'Đang thiếu ngủ nhẹ ⚠️';
    final volStr = s.weeklyGymVolumeKg >= 1000
        ? '${(s.weeklyGymVolumeKg / 1000).toStringAsFixed(1)} tấn'
        : '${s.weeklyGymVolumeKg.round()} kg';

    return CoachReplyDraft(
      title: 'Tổng kết Xu hướng 7 ngày qua',
      text: 'Phân tích dữ liệu 7 ngày gần nhất của **${s.fullName}**:\n'
          '• **Nước TB/ngày:** ${s.avgWater7dMl} ml ($waterStatus)\n'
          '• **Giấc ngủ TB/đêm:** ${s.avgSleep7dHours.toStringAsFixed(1)} giờ ($sleepStatus)\n'
          '• **Calo nạp TB/ngày:** ${s.avgCalories7d} kcal (mục tiêu ${s.calorieGoal} kcal)\n'
          '• **Tần suất tập:** **${s.weeklyWorkoutsCount} buổi/tuần** · Tổng Volume tạ **$volStr**\n'
          '${s.undertrainedMuscles.isNotEmpty ? "• **Cần bù tuần tới:** ${s.undertrainedMuscles.take(3).join(', ')}" : "• Các nhóm cơ đang được tập rất cân bằng!"}',
      metrics: [
        CoachMetricChip(
          label: 'Tập/tuần',
          value: '${s.weeklyWorkoutsCount} buổi',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Nước TB', value: '${s.avgWater7dMl} ml'),
        CoachMetricChip(
          label: 'Ngủ TB',
          value: '${s.avgSleep7dHours.toStringAsFixed(1)}h',
        ),
      ],
      actions: const [
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Xem biểu đồ Gym',
          payload: '2',
        ),
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Xem biểu đồ Calo',
          payload: '1',
        ),
      ],
      followUps: const [
        'Hôm nay tôi nên tập buổi Gym nào?',
        'Lộ trình giảm mỡ / tăng cơ cho tôi',
      ],
    );
  }

  static bool _isGreetingOrHelp(String norm) {
    final trimmed = norm.replaceAll(RegExp(r'[!?.]+'), '').trim();
    if (trimmed.length <= 24 &&
        const [
          'hi',
          'hello',
          'hey',
          'chao',
          'xin chao',
          'chao ban',
          'chao ai',
          'alo',
          'alo ban',
        ].contains(trimmed)) {
      return true;
    }
    return _matchesAny(norm, const [
      'ban la ai',
      'ban lam duoc gi',
      'co the giup gi',
      'huong dan su dung',
      'giup toi gi',
    ]);
  }

  static CoachReplyDraft _buildGreetingAndHelp(
    HealthSnapshot s,
    HealthScoreReport r,
    String? cloudSkipReason,
  ) {
    final cloudNote = cloudSkipReason == 'guest'
        ? '\n\n💡 *Mẹo:* Hiện bạn đang ở **Chế độ Khách (Offline)**. Đăng nhập tài khoản ở tab **Hồ sơ** để mở khóa **Cloud AI & Vision** phân tích tự do mọi câu hỏi và ảnh món ăn nhé!'
        : '';
    return CoachReplyDraft(
      title: 'Xin chào ${s.fullName}! 👋',
      text:
          'Mình là **HealthMate AI Coach Pro** — trợ lý sức khỏe cá nhân hóa theo dữ liệu thật của bạn (điểm hôm nay: **${r.totalScore}/100**).\n\n'
          'Bạn có thể nhờ mình làm ngay:\n'
          '• **Ghi nhật ký bằng tiếng Việt tự nhiên:** *"Vừa ăn 1 tô phở bò, uống 350ml nước"* hoặc *"Tối qua ngủ 7.5 tiếng"*.\n'
          '• **Tra cứu & so sánh món ăn:** *"1 tô bún bò bao nhiêu calo?"* hoặc *"So sánh phở bò và cơm tấm"*.\n'
          '• **Hướng dẫn kỹ thuật 40+ bài Gym:** *"Cách tập Bench Press"* hoặc *"Kỹ thuật Squat chuẩn"*.\n'
          '• **Gửi ảnh bữa ăn (📷):** phân tích Kcal/Macro, trả lời câu hỏi theo ảnh và lưu 1 chạm!$cloudNote',
      metrics: [
        CoachMetricChip(
          label: 'Điểm hôm nay',
          value: '${r.totalScore}/100',
          isHighlight: true,
        ),
        CoachMetricChip(
          label: 'Còn lại',
          value: '${(s.calorieGoal - s.caloriesIntake).clamp(0, 9999)} kcal',
        ),
      ],
      actions: cloudSkipReason == 'guest'
          ? const [
              CoachAction(
                type: CoachActionType.jumpTab,
                label: 'Đăng nhập bật Cloud AI',
                payload: '4',
              ),
            ]
          : const [],
      followUps: const [
        'Chấm điểm sức khỏe hôm nay',
        'So sánh phở bò và bún bò Huế',
        'Cách tập Bench Press chuẩn kỹ thuật',
      ],
    );
  }

  static CoachReplyDraft _buildFoodComparison(
    List<FoodCatalogItem> foods,
    HealthSnapshot s,
  ) {
    final a = foods[0];
    final b = foods[1];
    final isCutting = _normalize(s.goalModeLabel).contains('giam');
    final kcalLeft = s.calorieGoal - s.caloriesIntake;

    final FoodCatalogItem winner;
    final String reason;
    if (isCutting) {
      winner = a.calories <= b.calories ? a : b;
      reason =
          'ít năng lượng hơn (${winner.calories} kcal), dễ giữ thâm hụt cho mục tiêu **${s.goalModeLabel}**';
    } else {
      winner = a.proteinG >= b.proteinG ? a : b;
      reason =
          'giàu đạm hơn (**${winner.proteinG.round()}g đạm**), hỗ trợ phục hồi & tăng cơ tốt hơn';
    }

    CoachCardItem cardFor(FoodCatalogItem f) {
      final act = CoachAction(
        type: CoachActionType.addFood,
        label: '+ Thêm ${f.name}',
        payload: f.id,
      );
      return CoachCardItem(
        title: f.name,
        subtitle:
            '${f.servingLabel} · Đạm ${f.proteinG.round()}g · Carb ${f.carbsG.round()}g · Fat ${f.fatG.round()}g',
        badge: '${f.calories} kcal',
        kind: 'food',
        action: act,
      );
    }

    final cardA = cardFor(a);
    final cardB = cardFor(b);

    return CoachReplyDraft(
      title: 'So sánh: ${a.name} vs ${b.name}',
      text: 'So sánh nhanh 2 món theo ngân sách còn lại hôm nay (**$kcalLeft kcal**):\n'
          '• **${a.name} (${a.servingLabel}):** **${a.calories} kcal** · Đạm ${a.proteinG.round()}g · Carb ${a.carbsG.round()}g · Fat ${a.fatG.round()}g.\n'
          '• **${b.name} (${b.servingLabel}):** **${b.calories} kcal** · Đạm ${b.proteinG.round()}g · Carb ${b.carbsG.round()}g · Fat ${b.fatG.round()}g.\n\n'
          '✅ **Khuyến nghị cho bạn:** Chọn **${winner.name}** vì $reason.',
      metrics: [
        CoachMetricChip(
          label: a.name.split('(').first.trim(),
          value: '${a.calories} kcal',
          isHighlight: winner.id == a.id,
        ),
        CoachMetricChip(
          label: b.name.split('(').first.trim(),
          value: '${b.calories} kcal',
          isHighlight: winner.id == b.id,
        ),
      ],
      cards: [cardA, cardB],
      actions: [cardA.action!, cardB.action!],
      followUps: const [
        'Kiểm tra lượng Đạm & Macro hôm nay',
        'Gợi ý bữa ăn tiếp theo hợp Calo',
      ],
    );
  }

  static CoachReplyDraft _buildSingleFoodLookup(
    FoodCatalogItem food,
    HealthSnapshot s,
  ) {
    final kcalLeftBefore = s.calorieGoal - s.caloriesIntake;
    final kcalLeftAfter = kcalLeftBefore - food.calories;
    final fitLine = kcalLeftAfter >= 0
        ? '✅ **Hợp ngân sách hôm nay:** Ăn xong bạn vẫn còn **$kcalLeftAfter kcal**.'
        : '⚠️ **Sẽ vượt khoảng ${kcalLeftAfter.abs()} kcal** so với mục tiêu hôm nay — bạn có thể ăn nửa khẩu phần (~${(food.calories * 0.5).round()} kcal) hoặc bù bằng vận động nhẹ.';
    final proteinLine = food.proteinG >= 22
        ? '💪 Lượng đạm tốt (**${food.proteinG.round()}g**), phù hợp người tập luyện.'
        : '🥗 Lượng đạm trung bình (**${food.proteinG.round()}g**), có thể ăn kèm thêm 1–2 quả trứng luộc nếu cần tăng đạm.';

    final addAct = CoachAction(
      type: CoachActionType.addFood,
      label: '+ Thêm ${food.name}',
      payload: food.id,
    );

    return CoachReplyDraft(
      title: 'Dinh dưỡng: ${food.name}',
      text: 'Thông số chuẩn cho **1 khẩu phần ${food.name}** (${food.servingLabel} ~${food.servingGrams}g):\n'
          '• **Năng lượng:** **${food.calories} kcal**\n'
          '• **Macro:** Đạm **${food.proteinG.round()}g** · Carb **${food.carbsG.round()}g** · Chất béo **${food.fatG.round()}g**\n'
          '• $proteinLine\n'
          '• $fitLine',
      metrics: [
        CoachMetricChip(
          label: 'Năng lượng',
          value: '${food.calories} kcal',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Đạm', value: '${food.proteinG.round()}g'),
        CoachMetricChip(label: 'Carb', value: '${food.carbsG.round()}g'),
      ],
      cards: [
        CoachCardItem(
          title: food.name,
          subtitle:
              '${food.servingLabel} · Đạm ${food.proteinG.round()}g · Carb ${food.carbsG.round()}g · Fat ${food.fatG.round()}g',
          badge: '${food.calories} kcal',
          kind: 'food',
          action: addAct,
        ),
      ],
      actions: [addAct],
      followUps: [
        'So sánh ${food.name} và cơm ức gà',
        'Kiểm tra lượng Đạm & Macro hôm nay',
      ],
    );
  }

  static ExerciseItem? _matchExerciseInPrompt(String normPrompt) {
    ExerciseItem? best;
    int bestScore = 0;

    for (final ex in WorkoutCatalog.exercises) {
      final normName = _normalize(ex.name);
      final parenMatch = RegExp(r'\(([^)]+)\)').firstMatch(normName);
      final engName = parenMatch?.group(1)?.trim() ?? '';
      final viName = normName.replaceAll(RegExp(r'\([^)]*\)'), '').trim();
      final idPhrase = ex.id.replaceAll('_', ' ');

      var score = 0;
      if (engName.length >= 4 && normPrompt.contains(engName)) {
        score = 120 + engName.length;
      } else if (viName.length >= 4 && normPrompt.contains(viName)) {
        score = 115 + viName.length;
      } else if (idPhrase.length >= 4 && normPrompt.contains(idPhrase)) {
        score = 110 + idPhrase.length;
      } else if (engName.isNotEmpty) {
        final engWords = engName.split(' ').where((w) => w.length >= 4).toList();
        if (engWords.length >= 2 &&
            engWords.every((w) => normPrompt.contains(w))) {
          score = 95 + engWords.length * 10;
        }
      }

      if (score > bestScore) {
        bestScore = score;
        best = ex;
      }
    }
    return bestScore >= 95 ? best : null;
  }

  static CoachReplyDraft _buildExerciseTechniqueGuide(
    ExerciseItem ex,
    HealthSnapshot s,
  ) {
    final stepsText = ex.steps.isNotEmpty
        ? ex.steps
            .asMap()
            .entries
            .map((e) => '${e.key + 1}. ${e.value}')
            .join('\n')
        : '• Giữ lưng thẳng, siết cơ core, kiểm soát nhịp tạ xuống chậm 2 giây và đẩy lên dứt khoát.';
    final mistakeLine = ex.commonMistake.isNotEmpty
        ? '\n\n⚠️ **Lỗi hay gặp cần tránh:** ${ex.commonMistake}'
        : '';

    return CoachReplyDraft(
      title: 'Kỹ thuật: ${ex.name.split('(').first.trim()}',
      text: '**${ex.name}** — Nhóm cơ chính: **${ex.muscleGroup}**'
          '${ex.secondaryMuscles.isNotEmpty ? " (phụ: ${ex.secondaryMuscles})" : ""} · Dụng cụ: **${ex.equipment}**.\n'
          '${ex.description}\n\n'
          '**3 bước thực hiện chuẩn:**\n$stepsText$mistakeLine',
      metrics: [
        CoachMetricChip(
          label: 'Nhóm cơ',
          value: ex.muscleGroup,
          isHighlight: true,
        ),
        CoachMetricChip(
          label: 'Gợi ý',
          value: '${ex.defaultSets}×${ex.defaultReps}',
        ),
        CoachMetricChip(label: 'Dụng cụ', value: ex.equipment),
      ],
      actions: const [
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Mở thư viện Tập luyện',
          payload: '2',
        ),
      ],
      followUps: const [
        'Hôm nay tôi nên tập buổi Gym nào?',
        'Làm sao tăng tạ an toàn (Progressive Overload)?',
      ],
    );
  }

  static CoachReplyDraft _buildBodyMetricsBreakdown(HealthSnapshot s) {
    final bmi = s.bmi;
    final String bmiClass;
    if (bmi < 18.5) {
      bmiClass = 'Thiếu cân (gợi ý tăng cơ sạch)';
    } else if (bmi < 23.0) {
      bmiClass = 'Bình thường chuẩn Châu Á ✅';
    } else if (bmi < 25.0) {
      bmiClass = 'Thừa cân nhẹ (nên cắt mỡ nhẹ 250–350 kcal)';
    } else {
      bmiClass = 'Thừa cân (nên tạo thâm hụt calo đều & tập kết hợp)';
    }

    final estBmr = (10 * s.weightKg + 6.25 * s.heightCm - 5 * 21 + 5).round();
    final estTdee = (estBmr * 1.45).round();
    final idealMin = (18.5 * (s.heightCm / 100) * (s.heightCm / 100)).round();
    final idealMax = (22.9 * (s.heightCm / 100) * (s.heightCm / 100)).round();

    return CoachReplyDraft(
      title: 'Phân tích Chỉ số BMI · BMR · TDEE',
      text: 'Tính toán theo hồ sơ hiện tại (**${s.weightKg.toStringAsFixed(1)} kg**, **${s.heightCm.round()} cm**):\n'
          '• **BMI:** **${bmi.toStringAsFixed(1)}** — $bmiClass.\n'
          '• **Cân nặng lý tưởng (WHO Châu Á):** khoảng **$idealMin – $idealMax kg**.\n'
          '• **BMR ước tính (Mifflin-St Jeor):** ~**$estBmr kcal/ngày** (năng lượng duy trì cơ thể khi nghỉ).\n'
          '• **TDEE ước tính:** ~**$estTdee kcal/ngày** · Mục tiêu đang đặt: **${s.calorieGoal} kcal/ngày** (${s.goalModeLabel}).',
      metrics: [
        CoachMetricChip(
          label: 'BMI',
          value: bmi.toStringAsFixed(1),
          isHighlight: true,
        ),
        CoachMetricChip(label: 'BMR', value: '$estBmr kcal'),
        CoachMetricChip(label: 'TDEE', value: '~$estTdee kcal'),
      ],
      actions: const [
        CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Mở máy tính BMR/TDEE',
          payload: '1',
        ),
      ],
      followUps: const [
        'Lộ trình giảm mỡ / tăng cơ cho tôi',
        'Gợi ý bữa ăn tiếp theo hợp Calo',
      ],
    );
  }

  static CoachReplyDraft _buildHonestOfflineClarification({
    required String prompt,
    required HealthSnapshot snapshot,
    required CoachMode mode,
    String? cloudSkipReason,
  }) {
    final shortPrompt =
        prompt.length > 70 ? '${prompt.substring(0, 70)}...' : prompt;
    final String statusExplain;
    final actions = <CoachAction>[];

    if (cloudSkipReason == 'guest') {
      statusExplain =
          'Hiện bạn đang dùng **Chế độ Khách (Offline)** nên Cloud AI chưa được kích hoạt cho câu hỏi mở tự do.\n'
          '• Hãy nhấn nút **Đăng nhập bật Cloud AI** bên dưới (tab Hồ sơ) để hỏi đáp tự do mọi câu hỏi và phân tích ảnh món ăn bằng **Cloud AI Vision**!';
      actions.add(
        const CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Đăng nhập bật Cloud AI',
          payload: '4',
        ),
      );
    } else if (cloudSkipReason == 'offline') {
      statusExplain =
          'Thiết bị đang **không có kết nối mạng**, nên mình đang chạy bằng **AI Ngoại tuyến (On-Device)**.';
    } else if (cloudSkipReason == 'cloud_busy') {
      statusExplain =
          'Máy chủ **Cloud AI đang tạm bận hoặc phản hồi chậm**, nên mình tự chuyển sang chế độ ngoại tuyến để không bị treo.';
    } else {
      statusExplain =
          'Hiện mình đang chạy ở **Chế độ Ngoại tuyến (On-Device)** nên chỉ hỗ trợ chính xác các chủ đề sức khỏe đã tích hợp sẵn.';
    }

    return CoachReplyDraft(
      title: 'Chế độ Offline · Chưa hiểu rõ yêu cầu',
      text: 'Mình đã nhận câu hỏi: *"$shortPrompt"*.\n\n'
          '$statusExplain\n\n'
          'Ngay cả khi Offline, mình vẫn xử lý chuẩn các yêu cầu sau — bạn thử bấm gợi ý hoặc hỏi cụ thể hơn nhé:\n'
          '• **Tra cứu / so sánh món ăn:** *"1 tô bún bò bao nhiêu calo?"*, *"So sánh phở bò và cơm tấm"*\n'
          '• **Ghi nhật ký tự nhiên:** *"Ăn 1 đĩa cơm tấm và uống 400ml nước"*\n'
          '• **Kỹ thuật 40+ bài Gym:** *"Cách tập Bench Press"*, *"Kỹ thuật Squat"*\n'
          '• **Phân tích dữ liệu của bạn:** điểm sức khỏe, lượng đạm/calo, lịch tập hôm nay, giấc ngủ.',
      actions: actions,
      followUps: mode.quickPrompts.take(3).toList(),
    );
  }

  static GymTemplate _templateById(String id) {
    for (final t in WorkoutCatalog.defaultGymTemplates) {
      if (t.id == id) return t;
    }
    return WorkoutCatalog.defaultGymTemplates.first;
  }

  static FoodCatalogItem? _foodById(String id) {
    for (final f in VietnameseFoodCatalog.items) {
      if (f.id == id) return f;
    }
    return null;
  }

  static FoodCatalogItem? _pickBestFood({
    required int kcalBudget,
    required bool highProtein,
    String? excludeId,
  }) {
    final candidates = VietnameseFoodCatalog.items.where((f) {
      if (f.id == excludeId) return false;
      if (f.category == 'Ăn vặt' || f.category == 'Đồ uống & Sữa') return false;
      return f.calories <= kcalBudget + 80 && f.calories >= 120;
    }).toList();

    if (candidates.isEmpty) return VietnameseFoodCatalog.items.first;
    candidates.sort((a, b) {
      if (highProtein) {
        final pCmp = b.proteinG.compareTo(a.proteinG);
        if (pCmp != 0) return pCmp;
      }
      return (a.calories - kcalBudget)
          .abs()
          .compareTo((b.calories - kcalBudget).abs());
    });
    return candidates.first;
  }

  static bool _matchesAny(String normalized, List<String> keywords) {
    for (final k in keywords) {
      if (normalized.contains(k)) return true;
    }
    return false;
  }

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
