import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/repositories/ai_coach_repository.dart';
import 'package:uuid/uuid.dart';

class AiCoachState extends Equatable {
  const AiCoachState({
    this.messages = const [],
    this.isThinking = false,
    this.errorMessage,
  });

  final List<CoachMessage> messages;
  final bool isThinking;
  final String? errorMessage;

  AiCoachState copyWith({
    List<CoachMessage>? messages,
    bool? isThinking,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AiCoachState(
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [messages, isThinking, errorMessage];
}

class AiCoachCubit extends Cubit<AiCoachState> {
  AiCoachCubit({
    required AiCoachRepository repository,
    required Uuid uuid,
  })  : _repository = repository,
        _uuid = uuid,
        super(
          AiCoachState(
            messages: [
              CoachMessage(
                id: 'welcome',
                isUser: false,
                text:
                    'Xin chào! Mình là HealthMate Coach. Hỏi mình về nước uống, giấc ngủ, calo hoặc bấm gợi ý bên dưới để phân tích dữ liệu hôm nay của bạn nhé.',
                timestamp: DateTime.now(),
              ),
            ],
          ),
        );

  final AiCoachRepository _repository;
  final Uuid _uuid;

  Future<void> sendMessage({
    required String prompt,
    required HealthSnapshot snapshot,
  }) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty || state.isThinking) return;

    final userMsg = CoachMessage(
      id: _uuid.v4(),
      isUser: true,
      text: trimmed,
      timestamp: DateTime.now(),
    );

    emit(
      state.copyWith(
        messages: [...state.messages, userMsg],
        isThinking: true,
        clearError: true,
      ),
    );

    final res = await _repository.askCoach(prompt: trimmed, snapshot: snapshot);
    res.fold(
      (f) => emit(state.copyWith(isThinking: false, errorMessage: f.message)),
      (reply) => emit(
        state.copyWith(
          isThinking: false,
          messages: [...state.messages, reply],
        ),
      ),
    );
  }
}
