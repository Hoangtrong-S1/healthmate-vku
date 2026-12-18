import 'package:dartz/dartz.dart';
import 'package:healthmate_vku/core/error/failures.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/repositories/ai_coach_repository.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_coach_analyzer.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/natural_log_parser.dart';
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
    CoachMode mode = CoachMode.general,
    List<CoachMessage> history = const [],
  }) async {
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      return const Left(ValidationFailure('Vui lòng nhập câu hỏi của bạn.'));
    }

    // 0. Instant natural-language quick log (deterministic, works online & offline!)
    final quickLog = NaturalLogParser.tryParse(
      prompt: cleanPrompt,
      snapshot: snapshot,
    );
    if (quickLog != null) {
      return Right(
        CoachMessage(
          id: _uuid.v4(),
          isUser: false,
          title: quickLog.title,
          text: quickLog.text,
          timestamp: DateTime.now(),
          provider: 'on_device',
          mode: mode,
          metrics: quickLog.metrics,
          cards: quickLog.cards,
          actions: quickLog.actions,
          followUps: quickLog.followUps,
        ),
      );
    }

    // 1. Try Gemini Cloud Edge Function first when online & authenticated.
    final client = _supabase;
    if (client != null &&
        client.auth.currentSession != null &&
        await _connectivity.isOnline) {
      try {
        final recentHistory = history
            .where((m) => m.id != 'welcome')
            .toList()
            .reversed
            .take(6)
            .toList()
            .reversed
            .map(
              (m) => {
                'role': m.isUser ? 'user' : 'model',
                'text': m.text.length > 500
                    ? '${m.text.substring(0, 500)}...'
                    : m.text,
              },
            )
            .toList();

        final res = await client.functions.invoke(
          'health-coach',
          body: {
            'prompt': cleanPrompt,
            'mode': mode.key,
            'snapshot': snapshot.toJson(),
            'history': recentHistory,
          },
        );
        final data = res.data;
        if (data is Map && data['reply'] is String) {
          final sup = HealthCoachAnalyzer.inferSupplements(
            prompt: cleanPrompt,
            replyText: data['reply'] as String,
            snapshot: snapshot,
            mode: mode,
          );
          return Right(
            CoachMessage(
              id: _uuid.v4(),
              isUser: false,
              title: mode.title,
              text: sup.cleanReply,
              timestamp: DateTime.now(),
              provider: 'gemini',
              mode: mode,
              metrics: sup.metrics,
              cards: sup.cards,
              actions: sup.actions,
              followUps: sup.followUps,
            ),
          );
        }
      } catch (_) {
        // Gracefully degrade to on-device grounded analysis.
      }
    }

    // Grounded On-Device Expert Engine (always available offline)
    final draft = HealthCoachAnalyzer.analyze(
      prompt: cleanPrompt,
      snapshot: snapshot,
      mode: mode,
    );
    return Right(
      CoachMessage(
        id: _uuid.v4(),
        isUser: false,
        title: draft.title,
        text: draft.text,
        timestamp: DateTime.now(),
        provider: 'on_device',
        mode: mode,
        metrics: draft.metrics,
        cards: draft.cards,
        actions: draft.actions,
        followUps: draft.followUps,
      ),
    );
  }
}
