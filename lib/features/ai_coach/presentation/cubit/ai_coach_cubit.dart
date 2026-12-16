import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/repositories/ai_coach_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class AiCoachState extends Equatable {
  const AiCoachState({
    this.messages = const [],
    this.mode = CoachMode.general,
    this.isThinking = false,
    this.errorMessage,
  });

  final List<CoachMessage> messages;
  final CoachMode mode;
  final bool isThinking;
  final String? errorMessage;

  AiCoachState copyWith({
    List<CoachMessage>? messages,
    CoachMode? mode,
    bool? isThinking,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AiCoachState(
      messages: messages ?? this.messages,
      mode: mode ?? this.mode,
      isThinking: isThinking ?? this.isThinking,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [messages, mode, isThinking, errorMessage];
}

class AiCoachCubit extends Cubit<AiCoachState> {
  AiCoachCubit({
    required AiCoachRepository repository,
    required Uuid uuid,
    SharedPreferences? prefs,
  })  : _repository = repository,
        _uuid = uuid,
        _prefs = prefs,
        super(AiCoachState(messages: [_buildWelcome(CoachMode.general)]));

  static const _historyKeyPrefix = 'healthmate_coach_history_';
  static const _modeKeyPrefix = 'healthmate_coach_mode_';
  static const _maxStoredMessages = 30;

  final AiCoachRepository _repository;
  final Uuid _uuid;
  final SharedPreferences? _prefs;
  String? _loadedUserId;

  static CoachMessage _buildWelcome(CoachMode mode) {
    return CoachMessage(
      id: 'welcome',
      isUser: false,
      mode: mode,
      title: 'HealthMate AI Coach Pro',
      text:
          'Xin chào! Mình là **HealthMate Coach** — trợ lý kết nối trực tiếp với dữ liệu **Nước uống, Giấc ngủ, Dinh dưỡng & Gym** của bạn.\n\n'
          '• Chọn chế độ chuyên gia (**Tổng hợp / PT Gym / Dinh dưỡng / Phục hồi**) phía trên.\n'
          '• Bấm vào thẻ cảnh báo hoặc các nút gợi ý nhanh — bạn có thể thực thi ngay (+250ml nước, thêm món Việt, bắt đầu buổi tập Gym) từ câu trả lời của mình!',
      timestamp: DateTime.now(),
      followUps: mode.quickPrompts.take(3).toList(),
    );
  }

  /// Loads saved conversation & specialist mode for [userId].
  void loadForUser(String userId) {
    if (_loadedUserId == userId) return;
    _loadedUserId = userId;
    final prefs = _prefs;
    if (prefs == null) return;

    final savedMode = CoachMode.fromKey(prefs.getString('$_modeKeyPrefix$userId'));
    final raw = prefs.getString('$_historyKeyPrefix$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final parsed = decoded
            .whereType<Map>()
            .map((e) => CoachMessage.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (parsed.isNotEmpty) {
          emit(state.copyWith(messages: parsed, mode: savedMode, clearError: true));
          return;
        }
      } catch (_) {}
    }

    emit(
      state.copyWith(
        messages: [_buildWelcome(savedMode)],
        mode: savedMode,
        clearError: true,
      ),
    );
  }

  Future<void> setMode(CoachMode mode) async {
    if (state.mode == mode) return;
    emit(state.copyWith(mode: mode, clearError: true));
    final uid = _loadedUserId;
    if (uid != null) {
      await _prefs?.setString('$_modeKeyPrefix$uid', mode.key);
    }
  }

  Future<void> clearConversation() async {
    final fresh = [_buildWelcome(state.mode)];
    emit(state.copyWith(messages: fresh, isThinking: false, clearError: true));
    final uid = _loadedUserId;
    if (uid != null) {
      await _prefs?.remove('$_historyKeyPrefix$uid');
    }
  }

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
      mode: state.mode,
    );

    final historyBefore = List<CoachMessage>.from(state.messages);
    final withUser = [...state.messages, userMsg];

    emit(
      state.copyWith(
        messages: withUser,
        isThinking: true,
        clearError: true,
      ),
    );

    final res = await _repository.askCoach(
      prompt: trimmed,
      snapshot: snapshot,
      mode: state.mode,
      history: historyBefore,
    );
    if (isClosed) return;

    await res.fold(
      (f) async => emit(state.copyWith(isThinking: false, errorMessage: f.message)),
      (reply) async {
        final updated = [...withUser, reply];
        emit(
          state.copyWith(
            isThinking: false,
            messages: updated,
          ),
        );
        await _persist(updated);
      },
    );
  }

  Future<void> _persist(List<CoachMessage> messages) async {
    final uid = _loadedUserId;
    final prefs = _prefs;
    if (uid == null || prefs == null) return;
    final toSave = messages.length > _maxStoredMessages
        ? messages.sublist(messages.length - _maxStoredMessages)
        : messages;
    await prefs.setString(
      '$_historyKeyPrefix$uid',
      jsonEncode(toSave.map((m) => m.toJson()).toList()),
    );
  }
}
