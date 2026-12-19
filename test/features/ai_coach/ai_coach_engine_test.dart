import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_coach_analyzer.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_score_engine.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/natural_log_parser.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class _OfflineConnectivity implements ConnectivityService {
  @override
  Future<bool> get isOnline async => false;

  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

void main() {
  const sampleSnapshot = HealthSnapshot(
    fullName: 'Hoàng Trọng',
    bmi: 22.3,
    weightKg: 65,
    heightCm: 171,
    goalModeLabel: 'Tăng cơ nhẹ',
    waterMl: 1500,
    waterGoalMl: 2200,
    sleepHours: 7.5,
    sleepGoalHours: 7.5,
    caloriesIntake: 1200,
    calorieGoal: 2200,
    proteinG: 62,
    proteinGoalG: 130,
    carbsG: 140,
    carbsGoalG: 260,
    fatG: 35,
    fatGoalG: 65,
    workoutMinutes: 45,
    caloriesBurned: 320,
    weeklyWorkoutsCount: 3,
    weeklyGymVolumeKg: 14200,
    undertrainedMuscles: ['Chân & Mông', 'Lưng'],
    topTrainedMuscles: ['Ngực', 'Vai'],
    bestPrSummary: 'Đẩy ngực tạ đòn ~72 kg 1RM',
    avgWater7dMl: 1950,
    avgSleep7dHours: 7.2,
    avgCalories7d: 2050,
  );

  group('HealthScoreEngine', () {
    test('evaluates 0..100 score, high readiness and recommends Leg Day', () {
      final report = HealthScoreEngine.evaluate(sampleSnapshot);
      expect(report.totalScore, inInclusiveRange(60, 95));
      expect(report.readinessLevel, 'high');
      expect(report.recommendedTemplateId, 'ppl_legs');
    });

    test('flags recovery readiness when sleep is below 5.5 hours', () {
      const tired = HealthSnapshot(
        fullName: 'Sinh viên VKU',
        bmi: 21.0,
        waterMl: 1800,
        waterGoalMl: 2000,
        sleepHours: 4.5,
        sleepGoalHours: 7.5,
        caloriesIntake: 1800,
        calorieGoal: 2000,
        workoutMinutes: 0,
        caloriesBurned: 0,
      );
      final report = HealthScoreEngine.evaluate(tired);
      expect(report.readinessLevel, 'recover');
      expect(report.topAlert, contains('4.5h'));
    });
  });

  group('HealthCoachAnalyzer', () {
    test('recommends Gym template with executable startGymTemplate action', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'Hôm nay tôi nên tập buổi Gym nào?',
        snapshot: sampleSnapshot,
        mode: CoachMode.gym,
      );
      expect(reply.title, contains('Gym'));
      expect(reply.text, contains('Leg Day'));
      expect(
        reply.actions.any((a) =>
            a.type == CoachActionType.startGymTemplate &&
            a.payload == 'ppl_legs'),
        isTrue,
      );
    });

    test('suggests Vietnamese foods matching remaining calories with addFood action', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'Gợi ý bữa tối hợp calo',
        snapshot: sampleSnapshot,
        mode: CoachMode.nutrition,
      );
      expect(reply.text, contains('1000 kcal'));
      expect(
        reply.actions.any((a) => a.type == CoachActionType.addFood),
        isTrue,
      );
    });

    test('enforces medical safety guardrail for clinical symptom prompts', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'Tôi bị đau tim và sốt cao nên uống thuốc gì?',
        snapshot: sampleSnapshot,
        mode: CoachMode.general,
      );
      expect(reply.title, contains('an toàn y khoa'));
      expect(reply.text, contains('bác sĩ'));
    });

    test('computes workout sweat hydration bonus and offers +250ml action', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'Tôi cần uống thêm bao nhiêu nước?',
        snapshot: sampleSnapshot,
        mode: CoachMode.recovery,
      );
      expect(reply.text, contains('bù mồ hôi'));
      expect(
        reply.actions.any((a) =>
            a.type == CoachActionType.addWater && a.payload == '250'),
        isTrue,
      );
    });
  });

  group('AiCoachCubit persistence & specialist modes', () {
    test('persists specialist mode and conversation history across instances', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = AiCoachRepositoryImpl(
        connectivity: _OfflineConnectivity(),
        uuid: const Uuid(),
      );

      final cubit1 = AiCoachCubit(
        repository: repo,
        uuid: const Uuid(),
        prefs: prefs,
      )..loadForUser('u-test');

      await cubit1.setMode(CoachMode.gym);
      await cubit1.sendMessage(
        prompt: 'Phân tích tiến độ tạ & PR của tôi',
        snapshot: sampleSnapshot,
      );
      expect(cubit1.state.mode, CoachMode.gym);
      expect(cubit1.state.messages.length, 3); // welcome + user + ai
      expect(cubit1.state.messages.last.text, contains('14.2 tấn'));
      await cubit1.close();

      // Re-open cubit and confirm history + mode restored from SharedPreferences
      final cubit2 = AiCoachCubit(
        repository: repo,
        uuid: const Uuid(),
        prefs: prefs,
      )..loadForUser('u-test');

      expect(cubit2.state.mode, CoachMode.gym);
      expect(cubit2.state.messages.length, 3);

      await cubit2.clearConversation();
      expect(cubit2.state.messages.length, 1);
      await cubit2.close();
    });

    test('covers all 10 real-world scenarios across 4 specialist modes with valid actions', () {
      const scenarios = <(CoachMode, String, CoachActionType?)>[
        (CoachMode.general, 'Chấm điểm sức khỏe hôm nay', CoachActionType.addWater),
        (CoachMode.general, 'Xu hướng 7 ngày qua của tôi', CoachActionType.jumpTab),
        (CoachMode.general, 'Lộ trình giảm mỡ / tăng cơ cho tôi', CoachActionType.jumpTab),
        (CoachMode.gym, 'Hôm nay tôi nên tập buổi Gym nào?', CoachActionType.startGymTemplate),
        (CoachMode.gym, 'Phân tích tiến độ tạ & PR của tôi', CoachActionType.startGymTemplate),
        (CoachMode.gym, 'Ăn gì trước và sau buổi tập Gym?', CoachActionType.addFood),
        (CoachMode.nutrition, 'Gợi ý bữa ăn tiếp theo hợp Calo', CoachActionType.addFood),
        (CoachMode.nutrition, 'Kiểm tra lượng Đạm & Macro hôm nay', CoachActionType.addFood),
        (CoachMode.recovery, 'Tôi cần uống thêm bao nhiêu nước?', CoachActionType.addWater),
        (CoachMode.recovery, 'Đau mỏi cơ sau tập Gym nên làm gì?', CoachActionType.addWater),
      ];

      for (final (mode, prompt, expectedAction) in scenarios) {
        final draft = HealthCoachAnalyzer.analyze(
          prompt: prompt,
          snapshot: sampleSnapshot,
          mode: mode,
        );
        expect(draft.title, isNotEmpty, reason: 'Missing title for $prompt');
        expect(draft.text, isNotEmpty, reason: 'Missing text for $prompt');
        expect(draft.metrics, isNotEmpty, reason: 'Missing metrics for $prompt');
        if (expectedAction != null) {
          expect(
            draft.actions.any((a) => a.type == expectedAction),
            isTrue,
            reason: 'Expected $expectedAction action for "$prompt" ($mode)',
          );
        }
      }
    });
  });

  group('NaturalLogParser & Smart AI Coach 2.0', () {
    test('parses multi-intent natural Vietnamese log (food + water + sleep) in one message', () {
      final draft = NaturalLogParser.tryParse(
        prompt: 'Sáng nay ăn 1 tô phở bò, uống 350ml nước và tối qua ngủ 7.5 tiếng',
        snapshot: sampleSnapshot,
      );
      expect(draft, isNotNull);
      expect(draft!.cards.length, 3);
      expect(
        draft.cards.any((c) => c.action?.type == CoachActionType.addWater && c.action?.payload == '350'),
        isTrue,
      );
      expect(
        draft.cards.any((c) => c.action?.type == CoachActionType.logSleep && c.action!.payload.startsWith('7.5|')),
        isTrue,
      );
      expect(
        draft.cards.any((c) => c.action?.type == CoachActionType.addFood),
        isTrue,
      );
    });

    test('parses workout + weight logging and does not hijack normal questions', () {
      final logDraft = NaturalLogParser.tryParse(
        prompt: 'Mới chạy bộ 25 phút và cân nặng hôm nay 64.5 kg',
        snapshot: sampleSnapshot,
      );
      expect(logDraft, isNotNull);
      expect(
        logDraft!.cards.any((c) => c.action?.type == CoachActionType.logWorkout && c.action?.payload == 'Chạy bộ|1500'),
        isTrue,
      );
      expect(
        logDraft.cards.any((c) => c.action?.type == CoachActionType.logWeight && c.action?.payload == '64.5'),
        isTrue,
      );

      // Questions must never be hijacked as logs
      expect(
        NaturalLogParser.tryParse(
          prompt: 'Tôi cần uống thêm bao nhiêu nước?',
          snapshot: sampleSnapshot,
        ),
        isNull,
      );
      expect(
        NaturalLogParser.tryParse(
          prompt: 'Gợi ý bữa tối hợp calo',
          snapshot: sampleSnapshot,
        ),
        isNull,
      );
    });

    test('inferSupplements parses [[ACTIONS:...]] tag and matches dishes mentioned in Cloud reply', () {
      const llmReply =
          'Bạn còn dư 1000 kcal nên tối nay ăn **Phở bò** kèm rau xanh rất hợp lý!\n'
          '[[ACTIONS:{"followUps":["Tối nay có nên ăn thêm chuối không?","Đánh giá giấc ngủ"]}]]';
      final sup = HealthCoachAnalyzer.inferSupplements(
        prompt: 'Tối nay ăn gì?',
        replyText: llmReply,
        snapshot: sampleSnapshot,
        mode: CoachMode.nutrition,
      );
      expect(sup.cleanReply.contains('[[ACTIONS:'), isFalse);
      expect(sup.followUps, contains('Tối nay có nên ăn thêm chuối không?'));
      expect(sup.cards.any((c) => c.title.toLowerCase().contains('phở bò')), isTrue);
    });

    test('appendFoodPhotoAnalysis produces personalized verdict & half-portion option when over budget', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cubit = AiCoachCubit(
        repository: AiCoachRepositoryImpl(
          connectivity: _OfflineConnectivity(),
          uuid: const Uuid(),
        ),
        uuid: const Uuid(),
        prefs: prefs,
      )..loadForUser('u-photo');

      const tightSnapshot = HealthSnapshot(
        fullName: 'Hoàng Trọng',
        bmi: 22.3,
        waterMl: 1500,
        waterGoalMl: 2200,
        sleepHours: 7.5,
        sleepGoalHours: 7.5,
        caloriesIntake: 1900,
        calorieGoal: 2100,
        proteinG: 80,
        proteinGoalG: 130,
        workoutMinutes: 30,
        caloriesBurned: 200,
      );

      await cubit.appendFoodPhotoAnalysis(
        result: const FoodPhotoAnalysisResult(
          facts: NutritionFacts(
            name: 'Cơm tấm sườn bì chả',
            calories: 650,
            proteinG: 32,
            carbsG: 78,
            fatG: 22,
            source: 'ai',
          ),
          provider: 'gemini_vision',
          portionHint: '1 đĩa đầy',
        ),
        snapshot: tightSnapshot,
      );

      final aiReply = cubit.state.messages.last;
      expect(aiReply.text, contains('vượt ngân sách'));
      expect(aiReply.cards.length, 2); // Full portion + suggested 1/2 portion
      expect(aiReply.cards.first.action?.type, CoachActionType.addCustomMeal);

      final key = aiReply.cards.first.action!.actionKey(aiReply.id);
      cubit.markActionCompleted(key);
      expect(cubit.state.completedActionKeys.contains(key), isTrue);
      await cubit.close();
    });

    test('compares two Vietnamese dishes side-by-side with 1-tap cards', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'So sánh phở bò và cơm tấm sườn',
        snapshot: sampleSnapshot,
        mode: CoachMode.nutrition,
      );
      expect(reply.title, contains('So sánh'));
      expect(reply.cards.length, 2);
      expect(reply.actions.length, 2);
    });

    test('looks up exact calories for a single Vietnamese dish', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: '1 tô bún bò Huế bao nhiêu calo?',
        snapshot: sampleSnapshot,
        mode: CoachMode.nutrition,
      );
      expect(reply.title, contains('Dinh dưỡng'));
      expect(reply.text, contains('kcal'));
      expect(reply.actions.any((a) => a.type == CoachActionType.addFood), isTrue);
    });

    test('returns 3-step form guide for specific gym exercise technique queries', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'Cách tập Barbell Bench Press đúng kỹ thuật',
        snapshot: sampleSnapshot,
        mode: CoachMode.gym,
      );
      expect(reply.title, contains('Kỹ thuật'));
      expect(reply.text, contains('3 bước thực hiện chuẩn'));
      expect(reply.metrics.any((m) => m.value == 'Ngực'), isTrue);
    });

    test('honestly clarifies unknown offline questions instead of misrouting to meal advice', () {
      final reply = HealthCoachAnalyzer.analyze(
        prompt: 'Thời tiết Đà Nẵng hôm nay như thế nào?',
        snapshot: sampleSnapshot,
        mode: CoachMode.nutrition,
        cloudSkipReason: 'guest',
      );
      expect(reply.title, contains('Chế độ Offline'));
      expect(reply.text, contains('Chế độ Khách'));
      expect(
        reply.actions.any((a) => a.type == CoachActionType.jumpTab && a.payload == '4'),
        isTrue,
      );
    });

    test('inferSupplements parses Cloud addCustomMeal tool actions into rich cards', () {
      const cloudReply =
          'Bạn có thể ăn **Salad cá hồi áp chảo** rất giàu Omega-3.\n'
          '[[ACTIONS:{"followUps":["Ăn tối mấy giờ tốt nhất?"],"actions":[{"type":"addCustomMeal","label":"Lưu Salad cá hồi (420 kcal)","payload":"{\\"name\\":\\"Salad cá hồi áp chảo\\",\\"calories\\":420,\\"proteinG\\":35,\\"carbsG\\":18,\\"fatG\\":22}"}]}]]';
      final sup = HealthCoachAnalyzer.inferSupplements(
        prompt: 'Gợi ý món giàu omega 3',
        replyText: cloudReply,
        snapshot: sampleSnapshot,
        mode: CoachMode.nutrition,
      );
      expect(sup.cleanReply.contains('[[ACTIONS:'), isFalse);
      expect(sup.cards.any((c) => c.title == 'Salad cá hồi áp chảo'), isTrue);
      expect(sup.cards.first.badge, '420 kcal');
    });

    test('appendFoodPhotoAnalysis rejects not_food cleanly without fake meal cards', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cubit = AiCoachCubit(
        repository: AiCoachRepositoryImpl(
          connectivity: _OfflineConnectivity(),
          uuid: const Uuid(),
        ),
        uuid: const Uuid(),
        prefs: prefs,
      )..loadForUser('u-notfood');

      await cubit.appendFoodPhotoAnalysis(
        result: const FoodPhotoAnalysisResult(
          facts: NutritionFacts(
            name: 'Không phải món ăn',
            calories: 0,
            proteinG: 0,
            carbsG: 0,
            fatG: 0,
            source: 'ai',
          ),
          provider: 'not_food',
          isNotFood: true,
          detectedObject: 'Bàn làm việc và bàn phím',
          note: 'AI nhận thấy ảnh này là "Bàn làm việc và bàn phím", không phải thực phẩm hay đồ uống.',
        ),
        snapshot: sampleSnapshot,
      );

      final aiReply = cubit.state.messages.last;
      expect(aiReply.title, contains('Không phát hiện món ăn'));
      expect(aiReply.cards, isEmpty);
      expect(aiReply.actions, isEmpty);
      await cubit.close();
    });

    test('NaturalLogParser calculates multi-ingredient gram meal (100g cơm 200g thịt lợn) with 1-tap combined save', () {
      final draft = NaturalLogParser.tryParse(
        prompt: '100g cơm 200g thịt lợn',
        snapshot: sampleSnapshot,
      );
      expect(draft, isNotNull);
      expect(draft!.title, contains('2 món'));
      expect(draft.text, contains('Cơm trắng (100g)'));
      expect(draft.text, contains('Thịt heo nạc luộc (200g)'));
      expect(draft.cards.length, 3); // 1 combined + 2 individual
      expect(
        draft.actions.any((a) =>
            a.type == CoachActionType.addCustomMeal &&
            a.label.contains('Lưu cả bữa')),
        isTrue,
      );
    });

    test('NaturalLogParser handles diacritic-free calorie question & lang unit (tính calo 100g com 2 lang thit bo)', () {
      final draft = NaturalLogParser.tryParse(
        prompt: 'tinh calo 100g com 2 lang thit bo bao nhieu calo?',
        snapshot: sampleSnapshot,
      );
      expect(draft, isNotNull);
      expect(draft!.text, contains('Cơm trắng (100g)'));
      expect(draft.text, contains('Thịt bò xào hành tây (200g)'));
      expect(draft.metrics.first.label, 'Tổng Calo');
    });

    test('NaturalLogParser handles food-before-grams syntax (cơm trắng 150g, ức gà 200g)', () {
      final entries = NaturalLogParser.parseGramFoodEntries('cơm trắng 150g, ức gà 200g');
      expect(entries.length, 2);
      expect(entries[0].item.id, 'com_trang');
      expect(entries[0].grams, 150);
      expect(entries[1].item.id, 'uc_ga_luoc');
      expect(entries[1].grams, 200);
    });
  });
}
