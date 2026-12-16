import 'package:equatable/equatable.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';

class HealthScoreReport extends Equatable {
  const HealthScoreReport({
    required this.totalScore,
    required this.waterScore,
    required this.sleepScore,
    required this.nutritionScore,
    required this.workoutScore,
    required this.readinessLabel,
    required this.readinessLevel,
    required this.topAlert,
    required this.recommendedPrompt,
    required this.recommendedTemplateId,
  });

  final int totalScore; // 0..100
  final int waterScore; // 0..25
  final int sleepScore; // 0..25
  final int nutritionScore; // 0..25
  final int workoutScore; // 0..25
  final String readinessLabel;
  final String readinessLevel; // 'high' | 'moderate' | 'recover'
  final String topAlert;
  final String recommendedPrompt;
  final String recommendedTemplateId;

  @override
  List<Object?> get props => [
        totalScore,
        waterScore,
        sleepScore,
        nutritionScore,
        workoutScore,
        readinessLabel,
        readinessLevel,
        topAlert,
        recommendedPrompt,
        recommendedTemplateId,
      ];
}

/// Computes a deterministic 0–100 Health & Readiness Score plus proactive alerts
/// directly from the user's real SQLite health, nutrition, and Gym data.
class HealthScoreEngine {
  const HealthScoreEngine._();

  static HealthScoreReport evaluate(HealthSnapshot s) {
    // 1. Water pillar (0..25)
    final waterRatio = s.waterGoalMl > 0
        ? (s.waterMl / s.waterGoalMl).clamp(0.0, 1.0)
        : 0.0;
    final waterScore = (waterRatio * 25).round();

    // 2. Sleep pillar (0..25)
    final sleepRatio = s.sleepGoalHours > 0
        ? (s.sleepHours / s.sleepGoalHours).clamp(0.0, 1.0)
        : 0.0;
    final sleepScore = (sleepRatio * 25).round();

    // 3. Nutrition & Protein pillar (0..25)
    int nutritionScore;
    if (s.caloriesIntake <= 0) {
      nutritionScore = 0;
    } else {
      final calDiffRatio = s.calorieGoal > 0
          ? ((s.caloriesIntake - s.calorieGoal).abs() / s.calorieGoal)
          : 0.5;
      final calPart = ((1.0 - calDiffRatio.clamp(0.0, 1.0)) * 15).round();
      final proteinRatio = s.proteinGoalG > 0
          ? (s.proteinG / s.proteinGoalG).clamp(0.0, 1.0)
          : 0.5;
      final proteinPart = (proteinRatio * 10).round();
      nutritionScore = (calPart + proteinPart).clamp(0, 25);
    }

    // 4. Workout & Consistency pillar (0..25)
    final todayWorkoutPart = ((s.workoutMinutes / 45.0).clamp(0.0, 1.0) * 15);
    final weeklyPart = ((s.weeklyWorkoutsCount / 4.0).clamp(0.0, 1.0) * 10);
    final workoutScore = (todayWorkoutPart + weeklyPart).round().clamp(0, 25);

    final totalScore =
        (waterScore + sleepScore + nutritionScore + workoutScore).clamp(0, 100);

    // Readiness classification based on sleep + hydration + weekly load
    final String readinessLabel;
    final String readinessLevel;
    if (s.sleepHours > 0 && s.sleepHours < 5.5) {
      readinessLabel = 'Cần phục hồi nhẹ';
      readinessLevel = 'recover';
    } else if (s.sleepHours >= 7.0 && waterRatio >= 0.5) {
      readinessLabel = 'Sẵn sàng tập nặng';
      readinessLevel = 'high';
    } else {
      readinessLabel = 'Tập cường độ vừa';
      readinessLevel = 'moderate';
    }

    // Smart Gym template recommendation based on undertrained muscle groups
    final recommendedTemplateId = pickBestGymTemplate(s);

    // Pick the single highest-priority proactive alert
    final String topAlert;
    final String recommendedPrompt;
    final waterLeft = (s.waterGoalMl - s.waterMl).clamp(0, s.waterGoalMl);
    final proteinLeft = (s.proteinGoalG - s.proteinG).round();

    if (s.sleepHours > 0 && s.sleepHours < 6.0) {
      topAlert =
          'Bạn mới ngủ ${s.sleepHours.toStringAsFixed(1)}h — nên giảm tạ nhẹ 10% và ưu tiên phục hồi.';
      recommendedPrompt = 'Đánh giá giấc ngủ & mức độ sẵn sàng';
    } else if (waterLeft >= 700) {
      topAlert =
          'Còn thiếu $waterLeft ml nước (~${(waterLeft / 250).ceil()} cốc) để đạt mục tiêu hôm nay.';
      recommendedPrompt = 'Tôi cần uống thêm bao nhiêu nước?';
    } else if (s.caloriesIntake > 0 && proteinLeft >= 35) {
      topAlert =
          'Thiếu khoảng ${proteinLeft}g đạm so với mục tiêu ${s.proteinGoalG}g — cần bổ sung để giữ cơ.';
      recommendedPrompt = 'Kiểm tra lượng Đạm & Macro hôm nay';
    } else if (s.undertrainedMuscles.isNotEmpty) {
      final targetMuscles = s.undertrainedMuscles.take(2).join(', ');
      topAlert =
          'Tuần này nhóm cơ $targetMuscles chưa đủ set — xem giáo án Gym gợi ý hôm nay.';
      recommendedPrompt = 'Hôm nay tôi nên tập buổi Gym nào?';
    } else if (s.caloriesIntake == 0) {
      topAlert =
          'Bạn chưa ghi bữa ăn nào hôm nay — nhờ AI gợi ý thực đơn hợp ${s.calorieGoal} kcal nhé.';
      recommendedPrompt = 'Gợi ý bữa ăn tiếp theo hợp Calo';
    } else {
      topAlert =
          'Nhịp sinh hoạt hôm nay rất ổn ($totalScore/100 điểm) — xem phân tích chi tiết 4 trụ cột.';
      recommendedPrompt = 'Chấm điểm sức khỏe hôm nay';
    }

    return HealthScoreReport(
      totalScore: totalScore,
      waterScore: waterScore,
      sleepScore: sleepScore,
      nutritionScore: nutritionScore,
      workoutScore: workoutScore,
      readinessLabel: readinessLabel,
      readinessLevel: readinessLevel,
      topAlert: topAlert,
      recommendedPrompt: recommendedPrompt,
      recommendedTemplateId: recommendedTemplateId,
    );
  }

  /// Picks the best standard Gym template ID based on undertrained muscles
  /// and user's weekly workout volume.
  static String pickBestGymTemplate(HealthSnapshot s) {
    if (s.weeklyWorkoutsCount == 0 && s.workoutMinutes == 0) {
      return 'full_body_beginner';
    }
    final under = s.undertrainedMuscles;
    if (under.contains('Chân & Mông')) return 'ppl_legs';
    if (under.contains('Lưng') || under.contains('Tay trước')) {
      return 'ppl_pull';
    }
    if (under.contains('Ngực') ||
        under.contains('Vai') ||
        under.contains('Tay sau')) {
      return 'ppl_push';
    }
    final last = (s.lastWorkoutName ?? '').toLowerCase();
    if (last.contains('push') || last.contains('ngực')) return 'ppl_pull';
    if (last.contains('pull') || last.contains('lưng')) return 'ppl_legs';
    if (last.contains('leg') || last.contains('chân')) return 'ppl_push';
    return 'upper_body';
  }
}
