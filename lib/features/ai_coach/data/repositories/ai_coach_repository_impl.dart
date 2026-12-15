import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/repositories/ai_coach_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class AiCoachRepositoryImpl implements AiCoachRepository {
  const AiCoachRepositoryImpl({
    required ConnectivityService connectivity,
    required Uuid uuid,
    SupabaseClient? supabaseClient,
  })  : _connectivity = connectivity,
        _uuid = uuid,
        _supabase = supabaseClient;

  final ConnectivityService _connectivity;
  final Uuid _uuid;
  final SupabaseClient? _supabase;

  @override
  Future<Either<Failure, CoachMessage>> askCoach({
    required String prompt,
    required HealthSnapshot snapshot,
  }) async {
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      return const Left(ValidationFailure('Vui lòng nhập câu hỏi của bạn.'));
    }

    // Try Gemini Cloud Edge Function first when online & authenticated.
    final client = _supabase;
    if (client != null &&
        client.auth.currentSession != null &&
        await _connectivity.isOnline) {
      try {
        final res = await client.functions.invoke(
          'health-coach',
          body: {'prompt': cleanPrompt, 'snapshot': snapshot.toJson()},
        );
        final data = res.data;
        if (data is Map && data['reply'] is String) {
          return Right(
            CoachMessage(
              id: _uuid.v4(),
              isUser: false,
              text: (data['reply'] as String).trim(),
              timestamp: DateTime.now(),
              provider: 'gemini',
            ),
          );
        }
      } catch (_) {
        // Gracefully degrade to on-device grounded analysis.
      }
    }

    // Grounded On-Device Health Analyzer (always available offline)
    final reply = _buildLocalGroundedAdvice(cleanPrompt, snapshot);
    return Right(
      CoachMessage(
        id: _uuid.v4(),
        isUser: false,
        text: reply,
        timestamp: DateTime.now(),
        provider: 'on_device',
      ),
    );
  }

  String _buildLocalGroundedAdvice(String prompt, HealthSnapshot s) {
    final lower = prompt.toLowerCase();
    final waterLeft = (s.waterGoalMl - s.waterMl).clamp(0, s.waterGoalMl);
    final kcalLeft = s.calorieGoal - s.caloriesIntake;

    if (lower.contains('nước') || lower.contains('nuoc') || lower.contains('water')) {
      if (waterLeft == 0) {
        return 'Tuyệt vời ${s.fullName}! Hôm nay bạn đã uống ${s.waterMl} ml và hoàn thành mục tiêu ${s.waterGoalMl} ml. Hãy duy trì uống từng ngụm nhỏ đều đặn nhé.';
      }
      return 'Hôm nay bạn đã uống ${s.waterMl}/${s.waterGoalMl} ml nước. Bạn còn thiếu khoảng $waterLeft ml — tương đương ${(waterLeft / 250).ceil()} cốc 250 ml nữa.';
    }

    if (lower.contains('ngủ') || lower.contains('ngu') || lower.contains('sleep')) {
      if (s.sleepHours == 0) {
        return 'Hôm nay bạn chưa ghi nhận giấc ngủ nào. Mục tiêu của bạn là ${s.sleepGoalHours.toStringAsFixed(1)} giờ — hãy bấm vào thẻ Giấc ngủ trên Dashboard để cập nhật nhé.';
      }
      final diff = s.sleepGoalHours - s.sleepHours;
      if (diff <= 0) {
        return 'Bạn đã ngủ ${s.sleepHours.toStringAsFixed(1)} giờ, đạt mục tiêu ${s.sleepGoalHours.toStringAsFixed(1)} giờ! Giữ giờ đi ngủ cố định sẽ giúp phục hồi tốt hơn.';
      }
      return 'Bạn ngủ ${s.sleepHours.toStringAsFixed(1)} giờ (thiếu ${diff.toStringAsFixed(1)} giờ so với mục tiêu). Tối nay hãy hạn chế màn hình 45 phút trước khi ngủ nhé.';
    }

    if (lower.contains('ăn') ||
        lower.contains('calo') ||
        lower.contains('bữa') ||
        lower.contains('dinh dưỡng')) {
      if (kcalLeft > 0) {
        return 'Bạn đã nạp ${s.caloriesIntake}/${s.calorieGoal} kcal hôm nay (còn dư khoảng $kcalLeft kcal). Gợi ý bữa nhẹ lành mạnh: ức gà/cá áp chảo, rau xanh luộc và 1 phần tinh bột chậm (~400–550 kcal).';
      }
      return 'Hôm nay bạn đã nạp ${s.caloriesIntake} kcal (vượt mục tiêu ${s.calorieGoal} kcal khoảng ${kcalLeft.abs()} kcal). Bạn có thể đi bộ nhẹ 20–30 phút và ưu tiên nước lọc buổi tối.';
    }

    // Default holistic daily analysis
    return 'Tổng quan hôm nay cho ${s.fullName} (BMI ${s.bmi.toStringAsFixed(1)}):\n'
        '• Nước uống: ${s.waterMl}/${s.waterGoalMl} ml${waterLeft > 0 ? " (còn thiếu $waterLeft ml)" : " (đạt mục tiêu)"}.\n'
        '• Dinh dưỡng: ${s.caloriesIntake}/${s.calorieGoal} kcal nạp vào.\n'
        '• Vận động: ${s.workoutMinutes} phút (~${s.caloriesBurned} kcal tiêu hao) · Giấc ngủ: ${s.sleepHours.toStringAsFixed(1)}h.\n'
        'Gợi ý: ${waterLeft > 500 ? "Ưu tiên uống thêm 1 cốc 250 ml ngay bây giờ" : "Duy trì nhịp sinh hoạt tốt và đi ngủ đúng giờ tối nay"}!';
  }
}
