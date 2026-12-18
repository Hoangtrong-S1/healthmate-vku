import 'package:equatable/equatable.dart';

/// Specialist persona modes for HealthMate AI Coach.
enum CoachMode {
  general(
    key: 'general',
    label: 'Tổng hợp',
    title: 'Trợ lý Sức khỏe Toàn diện',
    shortHint: 'Hỏi về sức khỏe, nước, ngủ, ăn uống, tập luyện...',
  ),
  gym(
    key: 'gym',
    label: 'PT Gym',
    title: 'Huấn luyện viên Gym & Tăng cơ',
    shortHint: 'Hỏi về lịch PPL, tăng tạ, phục hồi cơ, phá PR...',
  ),
  nutrition(
    key: 'nutrition',
    label: 'Dinh dưỡng',
    title: 'Chuyên gia Dinh dưỡng & Macro',
    shortHint: 'Hỏi về thực đơn sinh viên, thiếu đạm, cắt mỡ...',
  ),
  recovery(
    key: 'recovery',
    label: 'Phục hồi',
    title: 'Chuyên gia Giấc ngủ & Phục hồi',
    shortHint: 'Hỏi về ngủ sâu, giãn cơ DOMS, bù nước...',
  );

  const CoachMode({
    required this.key,
    required this.label,
    required this.title,
    required this.shortHint,
  });

  final String key;
  final String label;
  final String title;
  final String shortHint;

  List<String> get quickPrompts => switch (this) {
        CoachMode.general => const [
            'Chấm điểm sức khỏe hôm nay',
            'Xu hướng 7 ngày qua của tôi',
            'Hôm nay nên ưu tiên làm gì nhất?',
            'Lộ trình giảm mỡ / tăng cơ cho tôi',
          ],
        CoachMode.gym => const [
            'Hôm nay tôi nên tập buổi Gym nào?',
            'Phân tích tiến độ tạ & PR của tôi',
            'Làm sao tăng tạ an toàn (Progressive Overload)?',
            'Ăn gì trước và sau buổi tập Gym?',
          ],
        CoachMode.nutrition => const [
            'Gợi ý bữa ăn tiếp theo hợp Calo',
            'Kiểm tra lượng Đạm & Macro hôm nay',
            'Thực đơn sinh viên đủ đạm giá rẻ',
            'Nên ăn gì nếu lỡ vượt Calo?',
          ],
        CoachMode.recovery => const [
            'Đánh giá giấc ngủ & mức độ sẵn sàng',
            'Tôi cần uống thêm bao nhiêu nước?',
            'Đau mỏi cơ sau tập Gym nên làm gì?',
            'Lịch đi ngủ giúp tăng cơ tốt nhất',
          ],
      };

  static CoachMode fromKey(String? raw) {
    for (final m in values) {
      if (m.key == raw) return m;
    }
    return CoachMode.general;
  }
}

enum CoachActionType {
  addWater,
  addFood,
  addCustomMeal,
  logSleep,
  logWeight,
  logWorkout,
  startGymTemplate,
  jumpTab;

  static CoachActionType fromKey(String? raw) {
    for (final t in values) {
      if (t.name == raw) return t;
    }
    return CoachActionType.jumpTab;
  }
}

/// Interactive one-tap action attached to an AI Coach reply.
class CoachAction extends Equatable {
  const CoachAction({
    required this.type,
    required this.label,
    this.payload = '',
  });

  final CoachActionType type;
  final String label;

  /// Meaning depends on [type]:
  /// - `addWater`: ml integer as string (e.g. '250')
  /// - `addFood`: food catalog ID or 'id|multiplier' (e.g. 'com_uc_ga' or 'pho_bo|1.5')
  /// - `addCustomMeal`: JSON object {name, calories, proteinG, carbsG, fatG, mealType?}
  /// - `logSleep`: 'hours|quality' (e.g. '7.5|4')
  /// - `logWeight`: weight in kg (e.g. '64.5')
  /// - `logWorkout`: 'activityType|durationSeconds' (e.g. 'Chạy bộ|1500')
  /// - `startGymTemplate`: gym template ID (e.g. 'ppl_pull')
  /// - `jumpTab`: tab index ('0'..'4')
  final String payload;

  /// Unique key to track whether this action was already executed in a message.
  String actionKey(String messageId) => '$messageId::${type.name}::$payload';

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'label': label,
        'payload': payload,
      };

  factory CoachAction.fromJson(Map<String, dynamic> json) => CoachAction(
        type: CoachActionType.fromKey(json['type'] as String?),
        label: (json['label'] as String?) ?? '',
        payload: (json['payload'] as String?) ?? '',
      );

  @override
  List<Object?> get props => [type, label, payload];
}

/// Visual structured item card rendered inside an AI Coach response
/// (e.g. suggested dish, workout routine, parsed natural-log entry, or food photo verdict).
class CoachCardItem extends Equatable {
  const CoachCardItem({
    required this.title,
    required this.subtitle,
    this.badge,
    this.kind = 'info', // 'food' | 'workout' | 'water' | 'sleep' | 'weight' | 'info'
    this.action,
  });

  final String title;
  final String subtitle;
  final String? badge;
  final String kind;
  final CoachAction? action;

  Map<String, dynamic> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'badge': badge,
        'kind': kind,
        'action': action?.toJson(),
      };

  factory CoachCardItem.fromJson(Map<String, dynamic> json) => CoachCardItem(
        title: (json['title'] as String?) ?? '',
        subtitle: (json['subtitle'] as String?) ?? '',
        badge: json['badge'] as String?,
        kind: (json['kind'] as String?) ?? 'info',
        action: json['action'] is Map
            ? CoachAction.fromJson(Map<String, dynamic>.from(json['action'] as Map))
            : null,
      );

  @override
  List<Object?> get props => [title, subtitle, badge, kind, action];
}

class CoachMetricChip extends Equatable {
  const CoachMetricChip({
    required this.label,
    required this.value,
    this.isHighlight = false,
  });

  final String label;
  final String value;
  final bool isHighlight;

  Map<String, dynamic> toJson() => {
        'label': label,
        'value': value,
        'isHighlight': isHighlight,
      };

  factory CoachMetricChip.fromJson(Map<String, dynamic> json) =>
      CoachMetricChip(
        label: (json['label'] as String?) ?? '',
        value: (json['value'] as String?) ?? '',
        isHighlight: json['isHighlight'] == true,
      );

  @override
  List<Object?> get props => [label, value, isHighlight];
}

class CoachMessage extends Equatable {
  const CoachMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.provider = 'on_device',
    this.mode = CoachMode.general,
    this.title,
    this.metrics = const [],
    this.cards = const [],
    this.actions = const [],
    this.followUps = const [],
    this.imageLabel,
  });

  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final String provider; // 'gemini' | 'on_device' | 'gemini_vision' | 'smart_offline'
  final CoachMode mode;
  final String? title;
  final List<CoachMetricChip> metrics;
  final List<CoachCardItem> cards;
  final List<CoachAction> actions;
  final List<String> followUps;
  final String? imageLabel;

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'provider': provider,
        'mode': mode.key,
        'title': title,
        'metrics': metrics.map((m) => m.toJson()).toList(),
        'cards': cards.map((c) => c.toJson()).toList(),
        'actions': actions.map((a) => a.toJson()).toList(),
        'followUps': followUps,
        'imageLabel': imageLabel,
      };

  factory CoachMessage.fromJson(Map<String, dynamic> json) {
    final rawMetrics = (json['metrics'] as List?) ?? const [];
    final rawCards = (json['cards'] as List?) ?? const [];
    final rawActions = (json['actions'] as List?) ?? const [];
    final rawFollowUps = (json['followUps'] as List?) ?? const [];
    return CoachMessage(
      id: (json['id'] as String?) ?? 'msg',
      isUser: json['isUser'] == true,
      text: (json['text'] as String?) ?? '',
      timestamp: DateTime.tryParse((json['timestamp'] as String?) ?? '') ??
          DateTime.now(),
      provider: (json['provider'] as String?) ?? 'on_device',
      mode: CoachMode.fromKey(json['mode'] as String?),
      title: json['title'] as String?,
      metrics: rawMetrics
          .whereType<Map>()
          .map((e) => CoachMetricChip.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      cards: rawCards
          .whereType<Map>()
          .map((e) => CoachCardItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      actions: rawActions
          .whereType<Map>()
          .map((e) => CoachAction.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      followUps: rawFollowUps.map((e) => e.toString()).toList(),
      imageLabel: json['imageLabel'] as String?,
    );
  }

  @override
  List<Object?> get props => [
        id,
        isUser,
        text,
        timestamp,
        provider,
        mode,
        title,
        metrics,
        cards,
        actions,
        followUps,
        imageLabel,
      ];
}

class HealthSnapshot extends Equatable {
  const HealthSnapshot({
    required this.fullName,
    required this.bmi,
    required this.waterMl,
    required this.waterGoalMl,
    required this.sleepHours,
    required this.sleepGoalHours,
    required this.caloriesIntake,
    required this.calorieGoal,
    required this.workoutMinutes,
    required this.caloriesBurned,
    this.weightKg = 65.0,
    this.heightCm = 170.0,
    this.goalModeLabel = 'Giữ cân',
    this.proteinG = 0,
    this.proteinGoalG = 120,
    this.carbsG = 0,
    this.carbsGoalG = 220,
    this.fatG = 0,
    this.fatGoalG = 65,
    this.todayMealNames = const [],
    this.weeklyWorkoutsCount = 0,
    this.weeklyGymVolumeKg = 0,
    this.undertrainedMuscles = const [],
    this.topTrainedMuscles = const [],
    this.bestPrSummary,
    this.lastWorkoutName,
    this.avgWater7dMl = 0,
    this.avgSleep7dHours = 0,
    this.avgCalories7d = 0,
  });

  final String fullName;
  final double bmi;
  final int waterMl;
  final int waterGoalMl;
  final double sleepHours;
  final double sleepGoalHours;
  final int caloriesIntake;
  final int calorieGoal;
  final int workoutMinutes;
  final int caloriesBurned;

  // Extended Pro Nutrition, Gym & 7-day Trend Context
  final double weightKg;
  final double heightCm;
  final String goalModeLabel;
  final double proteinG;
  final int proteinGoalG;
  final double carbsG;
  final int carbsGoalG;
  final double fatG;
  final int fatGoalG;
  final List<String> todayMealNames;
  final int weeklyWorkoutsCount;
  final double weeklyGymVolumeKg;
  final List<String> undertrainedMuscles;
  final List<String> topTrainedMuscles;
  final String? bestPrSummary;
  final String? lastWorkoutName;
  final int avgWater7dMl;
  final double avgSleep7dHours;
  final int avgCalories7d;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'bmi': double.parse(bmi.toStringAsFixed(1)),
        'weightKg': double.parse(weightKg.toStringAsFixed(1)),
        'heightCm': double.parse(heightCm.toStringAsFixed(0)),
        'goalModeLabel': goalModeLabel,
        'waterMl': waterMl,
        'waterGoalMl': waterGoalMl,
        'sleepHours': sleepHours,
        'sleepGoalHours': sleepGoalHours,
        'caloriesIntake': caloriesIntake,
        'calorieGoal': calorieGoal,
        'proteinG': double.parse(proteinG.toStringAsFixed(1)),
        'proteinGoalG': proteinGoalG,
        'carbsG': double.parse(carbsG.toStringAsFixed(1)),
        'carbsGoalG': carbsGoalG,
        'fatG': double.parse(fatG.toStringAsFixed(1)),
        'fatGoalG': fatGoalG,
        'todayMealNames': todayMealNames,
        'workoutMinutes': workoutMinutes,
        'caloriesBurned': caloriesBurned,
        'weeklyWorkoutsCount': weeklyWorkoutsCount,
        'weeklyGymVolumeKg': weeklyGymVolumeKg.round(),
        'undertrainedMuscles': undertrainedMuscles,
        'topTrainedMuscles': topTrainedMuscles,
        'bestPrSummary': bestPrSummary,
        'lastWorkoutName': lastWorkoutName,
        'avgWater7dMl': avgWater7dMl,
        'avgSleep7dHours': double.parse(avgSleep7dHours.toStringAsFixed(1)),
        'avgCalories7d': avgCalories7d,
      };

  @override
  List<Object?> get props => [
        fullName,
        bmi,
        waterMl,
        waterGoalMl,
        sleepHours,
        sleepGoalHours,
        caloriesIntake,
        calorieGoal,
        workoutMinutes,
        caloriesBurned,
        weightKg,
        heightCm,
        goalModeLabel,
        proteinG,
        proteinGoalG,
        carbsG,
        carbsGoalG,
        fatG,
        fatGoalG,
        todayMealNames,
        weeklyWorkoutsCount,
        weeklyGymVolumeKg,
        undertrainedMuscles,
        topTrainedMuscles,
        bestPrSummary,
        lastWorkoutName,
        avgWater7dMl,
        avgSleep7dHours,
        avgCalories7d,
      ];
}
