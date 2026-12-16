import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_coach_analyzer.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_score_engine.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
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
  });
}
