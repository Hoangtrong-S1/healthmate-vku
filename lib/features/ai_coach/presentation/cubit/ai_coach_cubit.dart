import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/repositories/ai_coach_repository.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class AiCoachState extends Equatable {
  const AiCoachState({
    this.messages = const [],
    this.mode = CoachMode.general,
    this.isThinking = false,
    this.thinkingLabel,
    this.errorMessage,
    this.completedActionKeys = const {},
    this.animatingMessageId,
  });

  final List<CoachMessage> messages;
  final CoachMode mode;
  final bool isThinking;
  final String? thinkingLabel;
  final String? errorMessage;
  final Set<String> completedActionKeys;
  final String? animatingMessageId;

  bool get isFreshConversation =>
      messages.length <= 1 && (messages.isEmpty || messages.first.id == 'welcome');

  AiCoachState copyWith({
    List<CoachMessage>? messages,
    CoachMode? mode,
    bool? isThinking,
    String? thinkingLabel,
    bool clearThinkingLabel = false,
    String? errorMessage,
    bool clearError = false,
    Set<String>? completedActionKeys,
    String? animatingMessageId,
    bool clearAnimating = false,
  }) {
    return AiCoachState(
      messages: messages ?? this.messages,
      mode: mode ?? this.mode,
      isThinking: isThinking ?? this.isThinking,
      thinkingLabel:
          clearThinkingLabel ? null : (thinkingLabel ?? this.thinkingLabel),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      completedActionKeys: completedActionKeys ?? this.completedActionKeys,
      animatingMessageId:
          clearAnimating ? null : (animatingMessageId ?? this.animatingMessageId),
    );
  }

  @override
  List<Object?> get props => [
        messages,
        mode,
        isThinking,
        thinkingLabel,
        errorMessage,
        completedActionKeys,
        animatingMessageId,
      ];
}

class AiCoachCubit extends Cubit<AiCoachState> {
  AiCoachCubit({
    required AiCoachRepository repository,
    required Uuid uuid,
    SharedPreferences? prefs,
    AiFoodPhotoService? photoAnalyzer,
  })  : _repository = repository,
        _uuid = uuid,
        _prefs = prefs,
        _photoAnalyzer = photoAnalyzer,
        super(AiCoachState(messages: [_buildWelcome(CoachMode.general)]));

  static const _historyKeyPrefix = 'healthmate_coach_history_';
  static const _modeKeyPrefix = 'healthmate_coach_mode_';
  static const _maxStoredMessages = 30;

  final AiCoachRepository _repository;
  final Uuid _uuid;
  final SharedPreferences? _prefs;
  final AiFoodPhotoService? _photoAnalyzer;
  String? _loadedUserId;

  bool get supportsPhotoInChat => _photoAnalyzer != null;
  bool get isCloudSessionActive => _repository.isCloudSessionActive;

  Future<PickedFoodPhoto?> pickPhotoForChat(ImageSource source) async {
    final analyzer = _photoAnalyzer;
    if (analyzer == null) return null;
    return analyzer.pickPhoto(source: source);
  }

  static CoachMessage _buildWelcome(CoachMode mode) {
    return CoachMessage(
      id: 'welcome',
      isUser: false,
      mode: mode,
      title: 'HealthMate AI Coach Pro',
      text:
          'Xin chào! Mình là **HealthMate Coach** — trợ lý kết nối trực tiếp với dữ liệu **Nước uống, Giấc ngủ, Dinh dưỡng & Gym** của bạn.\n\n'
          '• **Ghi nhật ký bằng câu nói tự nhiên:** thử nhắn *"Vừa uống 350ml nước và ăn 1 tô phở bò"* hoặc *"Tối qua ngủ 7 tiếng"*.\n'
          '• **Gửi ảnh bữa ăn (📷):** nhận ngay đánh giá Kcal/Macro theo ngân sách hôm nay và lưu 1 chạm!',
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
          emit(
            state.copyWith(
              messages: parsed,
              mode: savedMode,
              clearError: true,
              clearAnimating: true,
            ),
          );
          return;
        }
      } catch (_) {}
    }

    emit(
      state.copyWith(
        messages: [_buildWelcome(savedMode)],
        mode: savedMode,
        clearError: true,
        clearAnimating: true,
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

  void markActionCompleted(String actionKey) {
    if (state.completedActionKeys.contains(actionKey)) return;
    emit(
      state.copyWith(
        completedActionKeys: {...state.completedActionKeys, actionKey},
      ),
    );
  }

  void clearAnimating() {
    if (state.animatingMessageId != null) {
      emit(state.copyWith(clearAnimating: true));
    }
  }

  Future<void> clearConversation() async {
    final fresh = [_buildWelcome(state.mode)];
    emit(
      state.copyWith(
        messages: fresh,
        isThinking: false,
        clearThinkingLabel: true,
        clearError: true,
        completedActionKeys: const {},
        clearAnimating: true,
      ),
    );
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
        thinkingLabel: '${state.mode.label} AI đang phân tích dữ liệu thật của bạn...',
        clearError: true,
        clearAnimating: true,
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
      (f) async => emit(
        state.copyWith(
          isThinking: false,
          clearThinkingLabel: true,
          errorMessage: f.message,
        ),
      ),
      (reply) async {
        final updated = [...withUser, reply];
        emit(
          state.copyWith(
            isThinking: false,
            clearThinkingLabel: true,
            messages: updated,
            animatingMessageId: reply.id,
          ),
        );
        await _persist(updated);
      },
    );
  }

  /// Sends a staged [photo] with an optional custom [question].
  /// - When online + authenticated AND the user typed a custom question, routes
  ///   multimodally to `health-coach` so the Vision LLM answers the exact question.
  /// - Otherwise analyzes the photo with [AiFoodPhotoService] (Cloud Vision -> ML Kit OCR -> Offline).
  Future<void> sendPhotoWithQuestion({
    required PickedFoodPhoto photo,
    required HealthSnapshot snapshot,
    String question = '',
    String sourceLabel = 'Ảnh món ăn',
  }) async {
    final analyzer = _photoAnalyzer;
    if (analyzer == null || state.isThinking) return;

    final trimmedQuestion = question.trim();

    // True Multimodal Chat when user asks a custom question & Cloud AI is ready
    if (trimmedQuestion.isNotEmpty && _repository.isCloudSessionActive) {
      final userMsg = CoachMessage(
        id: _uuid.v4(),
        isUser: true,
        text: trimmedQuestion,
        imageLabel: sourceLabel,
        timestamp: DateTime.now(),
        mode: state.mode,
      );
      final historyBefore = List<CoachMessage>.from(state.messages);
      final withUser = [...state.messages, userMsg];

      emit(
        state.copyWith(
          messages: withUser,
          isThinking: true,
          thinkingLabel: 'Cloud AI Vision đang xem ảnh & trả lời câu hỏi của bạn...',
          clearError: true,
          clearAnimating: true,
        ),
      );

      final res = await _repository.askCoach(
        prompt: trimmedQuestion,
        snapshot: snapshot,
        mode: state.mode,
        history: historyBefore,
        imageBase64: base64Encode(photo.bytes),
        mimeType: photo.mimeType,
      );
      if (isClosed) return;

      await res.fold(
        (f) async => emit(
          state.copyWith(
            isThinking: false,
            clearThinkingLabel: true,
            errorMessage: f.message,
          ),
        ),
        (reply) async {
          final updated = [...withUser, reply];
          emit(
            state.copyWith(
              isThinking: false,
              clearThinkingLabel: true,
              messages: updated,
              animatingMessageId: reply.id,
            ),
          );
          await _persist(updated);
        },
      );
      return;
    }

    emit(
      state.copyWith(
        isThinking: true,
        thinkingLabel: 'Đang phân tích ảnh món ăn bằng AI Vision...',
        clearError: true,
        clearAnimating: true,
      ),
    );

    try {
      final result = await analyzer.analyzeImagePath(
        photo.path,
        fileName: photo.name,
        imageBytes: photo.bytes,
        question: trimmedQuestion.isEmpty ? null : trimmedQuestion,
      );
      if (isClosed) return;
      await appendFoodPhotoAnalysis(
        result: result,
        snapshot: snapshot,
        sourceLabel: sourceLabel,
        userPrompt: trimmedQuestion.isEmpty ? null : trimmedQuestion,
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isThinking: false,
          clearThinkingLabel: true,
          errorMessage: 'Không thể phân tích ảnh lúc này: $e',
        ),
      );
    }
  }

  /// Picks or captures a food photo directly inside the AI Coach chat,
  /// analyzes it with [AiFoodPhotoService], and returns a personalized
  /// verdict card grounded in the user's remaining calories & protein.
  Future<void> sendFoodPhoto({
    required ImageSource source,
    required HealthSnapshot snapshot,
    String? question,
  }) async {
    final analyzer = _photoAnalyzer;
    if (analyzer == null || state.isThinking) return;

    emit(
      state.copyWith(
        isThinking: true,
        thinkingLabel: 'Đang phân tích ảnh món ăn bằng AI Vision...',
        clearError: true,
        clearAnimating: true,
      ),
    );

    try {
      final result = await analyzer.captureAndAnalyze(
        source: source,
        question: question,
      );
      if (isClosed) return;
      if (result == null) {
        emit(state.copyWith(isThinking: false, clearThinkingLabel: true));
        return;
      }
      await appendFoodPhotoAnalysis(
        result: result,
        snapshot: snapshot,
        sourceLabel: source == ImageSource.camera
            ? 'Ảnh chụp trực tiếp'
            : 'Ảnh từ thư viện',
        userPrompt: question,
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isThinking: false,
          clearThinkingLabel: true,
          errorMessage: 'Không thể phân tích ảnh lúc này: $e',
        ),
      );
    }
  }

  /// Appends a user photo bubble + personalized AI nutrition verdict bubble
  /// from an analyzed [FoodPhotoAnalysisResult] (also directly unit-testable!).
  Future<void> appendFoodPhotoAnalysis({
    required FoodPhotoAnalysisResult result,
    required HealthSnapshot snapshot,
    String sourceLabel = 'Ảnh món ăn',
    String? userPrompt,
  }) async {
    final userMsg = CoachMessage(
      id: _uuid.v4(),
      isUser: true,
      text: (userPrompt != null && userPrompt.trim().isNotEmpty)
          ? userPrompt.trim()
          : 'Phân tích dinh dưỡng ảnh bữa ăn này giúp mình nhé!',
      imageLabel: sourceLabel,
      timestamp: DateTime.now(),
      mode: CoachMode.nutrition,
    );

    // Explicitly reject non-food images instead of fabricating a meal!
    if (result.isNotFood) {
      final aiMsg = CoachMessage(
        id: _uuid.v4(),
        isUser: false,
        title: 'Không phát hiện món ăn trong ảnh',
        text:
            '${result.note ?? "Ảnh bạn gửi không chứa thực phẩm hay đồ uống rõ ràng."}\n\n'
            '• Hãy chụp rõ đĩa/tô món ăn dưới ánh sáng đủ, hoặc chọn ảnh món ăn từ **Thư viện ảnh (Gallery)** để AI ước lượng Kcal & Macro chính xác nhé!',
        timestamp: DateTime.now(),
        provider: 'gemini',
        mode: CoachMode.nutrition,
        followUps: const [
          'Gợi ý bữa ăn tiếp theo hợp Calo',
          'Kiểm tra lượng Đạm & Macro hôm nay',
        ],
      );
      final updated = [...state.messages, userMsg, aiMsg];
      emit(
        state.copyWith(
          isThinking: false,
          clearThinkingLabel: true,
          messages: updated,
          animatingMessageId: aiMsg.id,
        ),
      );
      await _persist(updated);
      return;
    }

    final facts = result.facts;
    final kcalLeftBefore = snapshot.calorieGoal - snapshot.caloriesIntake;
    final kcalLeftAfter = kcalLeftBefore - facts.calories;
    final proteinLeft = (snapshot.proteinGoalG - snapshot.proteinG).round();
    final proteinPct = snapshot.proteinGoalG > 0
        ? ((facts.proteinG / snapshot.proteinGoalG) * 100).round()
        : 0;

    final String verdict;
    if (kcalLeftAfter >= 0) {
      verdict =
          '✅ **Phù hợp ngân sách hôm nay!** Sau khi ăn món này bạn vẫn còn **$kcalLeftAfter kcal** cho mục tiêu **${snapshot.goalModeLabel}**.';
    } else {
      verdict =
          '⚠️ **Hơi vượt ngân sách khoảng ${kcalLeftAfter.abs()} kcal** so với mục tiêu hôm nay — bạn có thể ăn **nửa phần (~${(facts.calories * 0.5).round()} kcal)** hoặc đi bộ nhẹ 25 phút sau bữa ăn nhé.';
    }

    final proteinNote = facts.proteinG >= 22
        ? '💪 **Giàu đạm:** cung cấp **${facts.proteinG.round()}g đạm** (~$proteinPct% mục tiêu ngày${proteinLeft > 0 ? ", rất tốt để bù ${proteinLeft}g đạm còn thiếu" : ""}).'
        : '🥗 **Đạm ở mức vừa (${facts.proteinG.round()}g):** nên kèm thêm 1–2 quả trứng luộc hoặc 100g ức gà nếu bạn đang tập Gym tăng cơ.';

    final itemsBreakdown = result.items.length > 1
        ? '\n• **Chi tiết các món nhận diện (${result.items.length} món):**\n${result.items.map((i) => '  - **${i.name}**${i.portion != null ? " (${i.portion})" : ""}: ${i.calories} kcal · Đạm ${i.proteinG.round()}g').join('\n')}'
        : '';

    final answerLine =
        (result.answer != null && result.answer!.trim().isNotEmpty)
            ? '\n• **Nhận xét từ AI Vision:** ${result.answer!.trim()}'
            : '';

    final fullMealPayload = jsonEncode({
      'name': facts.name,
      'calories': facts.calories,
      'proteinG': facts.proteinG,
      'carbsG': facts.carbsG,
      'fatG': facts.fatG,
    });

    final fullAction = CoachAction(
      type: CoachActionType.addCustomMeal,
      label: 'Lưu bữa ăn (${facts.calories} kcal)',
      payload: fullMealPayload,
    );

    final cards = <CoachCardItem>[
      CoachCardItem(
        title: facts.name,
        subtitle:
            '${result.portionHint ?? '1 phần tiêu chuẩn'} · Đạm ${facts.proteinG.round()}g · Carb ${facts.carbsG.round()}g · Fat ${facts.fatG.round()}g',
        badge: '${facts.calories} kcal',
        kind: 'food',
        action: fullAction,
      ),
    ];

    if (kcalLeftAfter < 0 && facts.calories >= 300) {
      final halfKcal = (facts.calories * 0.5).round();
      final halfAction = CoachAction(
        type: CoachActionType.addCustomMeal,
        label: 'Lưu nửa phần ($halfKcal kcal)',
        payload: jsonEncode({
          'name': '${facts.name} (1/2 phần)',
          'calories': halfKcal,
          'proteinG': double.parse((facts.proteinG * 0.5).toStringAsFixed(1)),
          'carbsG': double.parse((facts.carbsG * 0.5).toStringAsFixed(1)),
          'fatG': double.parse((facts.fatG * 0.5).toStringAsFixed(1)),
        }),
      );
      cards.add(
        CoachCardItem(
          title: '${facts.name} (Nửa phần gợi ý)',
          subtitle:
              'Giảm 50% khẩu phần · Đạm ${(facts.proteinG * 0.5).round()}g · Carb ${(facts.carbsG * 0.5).round()}g',
          badge: '$halfKcal kcal',
          kind: 'food',
          action: halfAction,
        ),
      );
    }

    final actions = <CoachAction>[fullAction];
    if (result.fallbackReason != null &&
        result.fallbackReason!.contains('Khách Offline')) {
      actions.add(
        const CoachAction(
          type: CoachActionType.jumpTab,
          label: 'Đăng nhập bật Cloud Vision',
          payload: '4',
        ),
      );
    }

    final noteLine =
        (result.note != null && result.note!.trim().isNotEmpty)
            ? '\n• *Ghi chú nhận diện:* ${result.note!.trim()}'
            : '';

    final aiMsg = CoachMessage(
      id: _uuid.v4(),
      isUser: false,
      title: 'Phân tích ảnh món ăn · ${facts.name}',
      text: '$verdict\n• $proteinNote$itemsBreakdown$answerLine$noteLine',
      timestamp: DateTime.now(),
      provider: result.provider == 'gemini_vision' ? 'gemini' : 'on_device',
      mode: CoachMode.nutrition,
      metrics: [
        CoachMetricChip(
          label: 'Năng lượng',
          value: '${facts.calories} kcal',
          isHighlight: true,
        ),
        CoachMetricChip(label: 'Đạm', value: '${facts.proteinG.round()}g'),
        CoachMetricChip(
          label: 'Còn lại',
          value: kcalLeftAfter >= 0
              ? '$kcalLeftAfter kcal'
              : 'Vượt ${kcalLeftAfter.abs()}',
        ),
      ],
      cards: cards,
      actions: actions,
      followUps: const [
        'Kiểm tra lượng Đạm & Macro hôm nay',
        'Gợi ý bữa ăn tiếp theo hợp Calo',
      ],
    );

    final updated = [...state.messages, userMsg, aiMsg];
    emit(
      state.copyWith(
        isThinking: false,
        clearThinkingLabel: true,
        messages: updated,
        animatingMessageId: aiMsg.id,
      ),
    );
    await _persist(updated);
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
