import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';

abstract class AiCoachRepository {
  bool get isCloudSessionActive => false;

  Future<Either<Failure, CoachMessage>> askCoach({
    required String prompt,
    required HealthSnapshot snapshot,
    CoachMode mode = CoachMode.general,
    List<CoachMessage> history = const [],
    String? imageBase64,
    String? mimeType,
  });
}
