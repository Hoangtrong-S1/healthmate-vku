import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/domain/services/health_score_engine.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/widgets/coach_message_bubble.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/widgets/coach_score_banner.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/app_shell_page.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/platform_mlkit.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/active_gym_session_page.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/post_workout_sheet.dart';
import 'package:image_picker/image_picker.dart';

class AiCoachPage extends StatefulWidget {
  const AiCoachPage({super.key});

  @override
  State<AiCoachPage> createState() => _AiCoachPageState();
}

class _AiCoachPageState extends State<AiCoachPage> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _scoreExpanded = false;
  PickedFoodPhoto? _stagedPhoto;
  String? _stagedPhotoLabel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final profile = context.read<AuthCubit>().currentProfile;
      if (profile != null) {
        context.read<AiCoachCubit>().loadForUser(profile.id);
      }
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  HealthSnapshot? _buildRichSnapshot(
    HealthState healthState,
    NutritionState nutritionState,
  ) {
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile == null) return null;

    final summary = healthState.summary;
    final workouts = healthState.recentWorkouts;
    final weeklyStats = WeeklyWorkoutStats.fromWorkouts(workouts);
    final muscleSets = GymAnalyticsEngine.weeklyMuscleSets(workouts);
    final prs = GymAnalyticsEngine.personalRecords(workouts);

    final undertrained = muscleSets.entries
        .where((e) => e.value < 6 && e.key != 'Bụng / Core')
        .map((e) => e.key)
        .toList();
    final topTrained = (muscleSets.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(2)
        .map((e) => e.key)
        .toList();

    final bestPr = prs.isNotEmpty
        ? '${prs.first.exerciseName.split('(').first.trim()} ~${prs.first.best1RM.round()} kg 1RM'
        : null;

    String? lastWorkoutName;
    if (workouts.isNotEmpty) {
      final meta = WorkoutSessionMeta.tryParse(workouts.first.note);
      lastWorkoutName = meta?.routineTitle ?? workouts.first.activityType;
    }

    int avgOfTrend(List<DailyTrendPoint> pts) {
      final nonZero = pts.where((p) => p.value > 0).toList();
      if (nonZero.isEmpty) return 0;
      return (nonZero.fold<double>(0, (s, p) => s + p.value) / nonZero.length)
          .round();
    }

    double avgDoubleOfTrend(List<DailyTrendPoint> pts) {
      final nonZero = pts.where((p) => p.value > 0).toList();
      if (nonZero.isEmpty) return 0;
      return nonZero.fold<double>(0, (s, p) => s + p.value) / nonZero.length;
    }

    final plan = nutritionState.caloriePlan;
    final caloriesToday = nutritionState.totalCalories > 0
        ? nutritionState.totalCalories
        : (summary?.caloriesIntake ?? 0);
    final calorieGoal = plan.dailyCalorieTarget > 0
        ? plan.dailyCalorieTarget
        : profile.dailyCalorieGoal;

    return HealthSnapshot(
      fullName: profile.fullName,
      bmi: profile.bmi,
      weightKg: profile.weightKg,
      heightCm: profile.heightCm,
      goalModeLabel: plan.goalMode.label,
      waterMl: summary?.waterMl ?? 0,
      waterGoalMl: profile.dailyWaterGoalMl,
      sleepHours: summary?.sleepHours ?? 0,
      sleepGoalHours: profile.dailySleepGoalHours,
      caloriesIntake: caloriesToday,
      calorieGoal: calorieGoal,
      proteinG: nutritionState.totalProtein,
      proteinGoalG: plan.proteinTargetG,
      carbsG: nutritionState.totalCarbs,
      carbsGoalG: plan.carbsTargetG,
      fatG: nutritionState.totalFat,
      fatGoalG: plan.fatTargetG,
      todayMealNames: nutritionState.meals.map((m) => m.name).take(6).toList(),
      workoutMinutes: summary?.workoutMinutes ?? 0,
      caloriesBurned: summary?.caloriesBurned ?? 0,
      weeklyWorkoutsCount: weeklyStats.sessionsThisWeek,
      weeklyGymVolumeKg: weeklyStats.volumeThisWeekKg,
      undertrainedMuscles: undertrained,
      topTrainedMuscles: topTrained,
      bestPrSummary: bestPr,
      lastWorkoutName: lastWorkoutName,
      avgWater7dMl: avgOfTrend(healthState.waterTrend),
      avgSleep7dHours: avgDoubleOfTrend(healthState.sleepTrend),
      avgCalories7d: avgOfTrend(nutritionState.calorieTrend),
    );
  }

  NutritionState _tryWatchNutritionState(BuildContext context) {
    try {
      return context.watch<NutritionCubit>().state;
    } catch (_) {
      return NutritionState.initial();
    }
  }

  NutritionState _tryReadNutritionState(BuildContext context) {
    try {
      return context.read<NutritionCubit>().state;
    } catch (_) {
      return NutritionState.initial();
    }
  }

  NutritionCubit? _tryReadNutritionCubit(BuildContext context) {
    try {
      return context.read<NutritionCubit>();
    } catch (_) {
      return null;
    }
  }

  void _send(String text) {
    final healthState = context.read<HealthCubit>().state;
    final nutritionState = _tryReadNutritionState(context);
    final snapshot = _buildRichSnapshot(healthState, nutritionState);
    if (snapshot == null) return;

    final staged = _stagedPhoto;
    final stagedLabel = _stagedPhotoLabel ?? 'Ảnh món ăn';
    _inputCtrl.clear();
    if (_scoreExpanded && (text.trim().isNotEmpty || staged != null)) {
      setState(() => _scoreExpanded = false);
    }

    if (staged != null) {
      setState(() {
        _stagedPhoto = null;
        _stagedPhotoLabel = null;
      });
      context.read<AiCoachCubit>().sendPhotoWithQuestion(
            photo: staged,
            question: text,
            snapshot: snapshot,
            sourceLabel: stagedLabel,
          );
      return;
    }

    context.read<AiCoachCubit>().sendMessage(prompt: text, snapshot: snapshot);
  }

  Future<void> _pickPhotoAndAnalyze() async {
    final coachCubit = context.read<AiCoachCubit>();
    if (!coachCubit.supportsPhotoInChat) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mở tab Ăn uống để quét ảnh món ăn bằng AI Vision 📷'),
        ),
      );
      return;
    }

    final healthState = context.read<HealthCubit>().state;
    final nutritionState = _tryReadNutritionState(context);
    final snapshot = _buildRichSnapshot(healthState, nutritionState);
    if (snapshot == null) return;

    final ImageSource? source = !isMobileMlKitSupported
        ? ImageSource.gallery
        : await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Gửi ảnh bữa ăn cho AI Coach',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'AI sẽ ước lượng Kcal, Đạm/Carb/Fat, đối chiếu ngân sách hôm nay và cho phép lưu 1 chạm.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1F0D9488),
                  child: Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                ),
                title: const Text('Chụp ảnh trực tiếp'),
                subtitle: const Text('Dùng camera điện thoại'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              const SizedBox(height: 6),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1FF97316),
                  child: Icon(Icons.photo_library_rounded, color: AppColors.calories),
                ),
                title: const Text('Chọn ảnh từ thư viện'),
                subtitle: const Text('Hỗ trợ Mobile, Desktop & Web'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || source == null) return;
    final picked = await coachCubit.pickPhotoForChat(source);
    if (!mounted || picked == null) return;
    setState(() {
      _stagedPhoto = picked;
      _stagedPhotoLabel = source == ImageSource.camera
          ? 'Ảnh chụp trực tiếp'
          : 'Ảnh từ thư viện';
    });
  }

  MealType _mealTypeForCurrentHour() {
    final hour = DateTime.now().hour;
    if (hour < 10) return MealType.breakfast;
    if (hour < 15) return MealType.lunch;
    if (hour < 21) return MealType.dinner;
    return MealType.snack;
  }

  Future<void> _executeAction(String messageId, CoachAction action) async {
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile == null) return;
    final coachCubit = context.read<AiCoachCubit>();
    final actionKey = action.actionKey(messageId);

    switch (action.type) {
      case CoachActionType.addWater:
        final ml = int.tryParse(action.payload) ?? 250;
        await context.read<HealthCubit>().logWater(
              userId: profile.id,
              amountMl: ml,
            );
        if (!mounted) return;
        coachCubit.markActionCompleted(actionKey);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã ghi nhanh +$ml ml nước từ AI Coach 💧')),
        );

      case CoachActionType.addFood:
        final parts = action.payload.split('|');
        final foodId = parts.first;
        final multiplier =
            parts.length > 1 ? (double.tryParse(parts[1]) ?? 1.0) : 1.0;
        final food = VietnameseFoodCatalog.items
            .where((f) => f.id == foodId)
            .firstOrNull;
        if (food == null) return;
        final nutritionCubit = _tryReadNutritionCubit(context);
        if (nutritionCubit == null) return;

        final mealType = _mealTypeForCurrentHour();
        final facts = food.toScaledFacts(multiplier);
        await nutritionCubit.addMeal(
          userId: profile.id,
          mealType: mealType,
          facts: facts,
        );
        if (!mounted) return;
        await context.read<HealthCubit>().loadDashboard(profile.id);
        if (!mounted) return;
        coachCubit.markActionCompleted(actionKey);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã thêm "${facts.name}" (${facts.calories} kcal) vào ${mealType.label} 🍽️',
            ),
          ),
        );

      case CoachActionType.addCustomMeal:
        final nutritionCubit = _tryReadNutritionCubit(context);
        if (nutritionCubit == null) return;
        try {
          final map = jsonDecode(action.payload) as Map<String, dynamic>;
          final facts = NutritionFacts(
            name: (map['name'] as String?) ?? 'Bữa ăn từ AI Coach',
            calories: ((map['calories'] as num?) ?? 300).round().clamp(1, 5000),
            proteinG: ((map['proteinG'] as num?) ?? 0).toDouble(),
            carbsG: ((map['carbsG'] as num?) ?? 0).toDouble(),
            fatG: ((map['fatG'] as num?) ?? 0).toDouble(),
            source: 'ai',
          );
          final mealType = _mealTypeForCurrentHour();
          await nutritionCubit.addMeal(
            userId: profile.id,
            mealType: mealType,
            facts: facts,
          );
          if (!mounted) return;
          await context.read<HealthCubit>().loadDashboard(profile.id);
          if (!mounted) return;
          coachCubit.markActionCompleted(actionKey);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Đã lưu "${facts.name}" (${facts.calories} kcal) vào ${mealType.label} 🍽️',
              ),
            ),
          );
        } catch (_) {}

      case CoachActionType.logSleep:
        final parts = action.payload.split('|');
        final hours = double.tryParse(parts.first) ?? 7.0;
        final quality = parts.length > 1 ? (int.tryParse(parts[1]) ?? 4) : 4;
        await context.read<HealthCubit>().logSleep(
              userId: profile.id,
              durationHours: hours,
              quality: quality,
            );
        if (!mounted) return;
        coachCubit.markActionCompleted(actionKey);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu giấc ngủ ${hours.toStringAsFixed(1)} giờ ($quality/5 sao) 🌙',
            ),
          ),
        );

      case CoachActionType.logWeight:
        final kg = double.tryParse(action.payload);
        if (kg == null) return;
        await context.read<HealthCubit>().logWeight(
              userId: profile.id,
              weightKg: kg,
              note: 'Ghi nhanh qua AI Coach',
            );
        if (!mounted) return;
        coachCubit.markActionCompleted(actionKey);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã cập nhật cân nặng ${kg.toStringAsFixed(1)} kg ⚖️'),
          ),
        );

      case CoachActionType.logWorkout:
        final parts = action.payload.split('|');
        final activity = parts.isNotEmpty ? parts.first : 'Khác';
        final sec = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1200) : 1200;
        await context.read<HealthCubit>().logWorkout(
              userId: profile.id,
              activityType: activity,
              durationSeconds: sec,
              userWeightKg: profile.weightKg,
              note: 'Ghi nhanh qua AI Coach',
            );
        if (!mounted) return;
        coachCubit.markActionCompleted(actionKey);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu buổi tập $activity (${(sec / 60).round()} phút) 🔥',
            ),
          ),
        );

      case CoachActionType.startGymTemplate:
        final template = WorkoutCatalog.defaultGymTemplates
            .where((t) => t.id == action.payload)
            .firstOrNull;
        final chosen = template ?? WorkoutCatalog.defaultGymTemplates.first;
        final exercises = chosen.exerciseIds.map(WorkoutCatalog.byId).toList();
        final history = context.read<HealthCubit>().state.recentWorkouts;

        final result = await Navigator.of(context).push<ActiveGymSessionResult>(
          MaterialPageRoute(
            builder: (_) => ActiveGymSessionPage(
              sessionTitle: chosen.title,
              initialExercises: exercises,
              history: history,
            ),
          ),
        );
        if (!mounted || result == null) return;

        final durationSec =
            result.durationSeconds < 60 ? 60 : result.durationSeconds;
        final kcal = WorkoutLog.estimateCalories(
          activityType: 'Gym',
          durationSeconds: durationSec,
          weightKg: profile.weightKg,
        );
        final totalVol = result.exercises.fold<double>(
          0,
          (sum, ex) => sum + ex.totalVolume,
        );
        final totalSets = result.exercises.fold<int>(
          0,
          (sum, ex) => sum + ex.completedSets,
        );

        final post = await showPostWorkoutSummarySheet(
          context,
          activityType: 'Gym',
          durationSeconds: durationSec,
          caloriesBurned: kcal,
          modeLabel: 'Gym Pro · ${result.title}',
          extraSummary:
              '$totalSets hiệp hoàn thành · Volume ${totalVol.round()} kg',
          prBadges: result.newPrBadges,
        );
        if (!mounted || post == null) return;

        final meta = WorkoutSessionMeta(
          mode: 'gym',
          rpe: post.rpe,
          userNote: post.note,
          routineTitle: result.title,
          exercises: result.exercises,
          prBadges: result.newPrBadges,
        );
        await context.read<HealthCubit>().logWorkout(
              userId: profile.id,
              activityType: 'Gym',
              durationSeconds: durationSec,
              userWeightKg: profile.weightKg,
              note: meta.encode(),
            );
        if (!mounted) return;
        coachCubit.markActionCompleted(actionKey);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu buổi tập "${result.title}" (Volume ${totalVol.round()} kg) 💪',
            ),
          ),
        );

      case CoachActionType.jumpTab:
        final tabIdx = int.tryParse(action.payload) ?? 0;
        AppShellPage.jumpToTab(context, tabIdx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthState = context.watch<HealthCubit>().state;
    final nutritionState = _tryWatchNutritionState(context);
    final snapshot = _buildRichSnapshot(healthState, nutritionState);
    final scoreReport =
        snapshot != null ? HealthScoreEngine.evaluate(snapshot) : null;

    return BlocConsumer<AiCoachCubit, AiCoachState>(
      listener: (context, state) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOut,
            );
          }
        });
      },
      builder: (context, state) {
        final lastAiIndex = state.messages.lastIndexWhere((m) => !m.isUser);
        final accent = coachModeAccent(state.mode);

        return Column(
          children: [
            // 1. Compact Collapsible Health Score Header (starts collapsed to maximize chat space)
            if (scoreReport != null)
              CoachScoreBanner(
                report: scoreReport,
                expanded: _scoreExpanded,
                onToggleExpand: () =>
                    setState(() => _scoreExpanded = !_scoreExpanded),
                onTapAlert: () => _send(scoreReport.recommendedPrompt),
              ),

            // 2. Clean Specialist Coach Mode Pill Bar + Reset Button
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: CoachMode.values.map((m) {
                          final selected = state.mode == m;
                          final mAccent = coachModeAccent(m);
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                m.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected ? mAccent : null,
                                ),
                              ),
                              avatar: Icon(
                                coachModeIcon(m),
                                size: 15,
                                color: selected
                                    ? mAccent
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              selected: selected,
                              selectedColor: mAccent.withValues(alpha: 0.14),
                              side: BorderSide(
                                color: selected
                                    ? mAccent.withValues(alpha: 0.45)
                                    : theme.dividerColor.withValues(alpha: 0.3),
                              ),
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) =>
                                  context.read<AiCoachCubit>().setMode(m),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tạo hội thoại mới',
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    onPressed: () {
                      context.read<AiCoachCubit>().clearConversation();
                      setState(() => _scoreExpanded = false);
                    },
                  ),
                ],
              ),
            ),

            // 2b. Compact Cloud AI vs Offline Guest indicator (tap to sign in)
            if (!context.read<AiCoachCubit>().isCloudSessionActive)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: InkWell(
                  onTap: () => AppShellPage.jumpToTab(context, 4),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.calories.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.calories.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cloud_off_rounded,
                          size: 14,
                          color: AppColors.calories,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'AI Ngoại tuyến (Chế độ Khách) · Nhấn để đăng nhập bật Cloud AI & Vision',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.calories,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: AppColors.calories,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 3. Conversation Feed OR Spacious Hero Welcome Hub
            Expanded(
              child: state.isFreshConversation && !state.isThinking
                  ? _CoachHeroWelcome(
                      mode: state.mode,
                      snapshot: snapshot,
                      scoreReport: scoreReport,
                      onPromptTap: _send,
                      onPhotoTap: _pickPhotoAndAnalyze,
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                      itemCount:
                          state.messages.length + (state.isThinking ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= state.messages.length) {
                          return CoachThinkingBubble(
                            mode: state.mode,
                            label: state.thinkingLabel,
                          );
                        }
                        final msg = state.messages[index];
                        return CoachMessageBubble(
                          message: msg,
                          isLatestAi: !msg.isUser && index == lastAiIndex,
                          completedActionKeys: state.completedActionKeys,
                          animateTyping: msg.id == state.animatingMessageId,
                          onAnimationComplete: () =>
                              context.read<AiCoachCubit>().clearAnimating(),
                          onActionTap: _executeAction,
                          onFollowUpTap: _send,
                        );
                      },
                    ),
            ),

            // 4. Modern Multimodal Pill Chat Composer (with staged photo preview)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: theme.dividerColor.withValues(alpha: 0.25),
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_stagedPhoto != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                Uint8List.fromList(_stagedPhoto!.bytes),
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 40,
                                  height: 40,
                                  color: accent.withValues(alpha: 0.2),
                                  child: Icon(
                                    Icons.image_rounded,
                                    size: 20,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _stagedPhotoLabel ?? 'Ảnh đã đính kèm',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Nhập câu hỏi kèm ảnh hoặc bấm Gửi để phân tích ngay',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Bỏ ảnh đính kèm',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() {
                                _stagedPhoto = null;
                                _stagedPhotoLabel = null;
                              }),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Gửi ảnh món ăn để AI phân tích',
                          onPressed:
                              state.isThinking ? null : _pickPhotoAndAnalyze,
                          style: IconButton.styleFrom(
                            backgroundColor: accent.withValues(alpha: 0.12),
                            foregroundColor: accent,
                          ),
                          icon:
                              const Icon(Icons.add_a_photo_outlined, size: 20),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _inputCtrl,
                            textInputAction: TextInputAction.send,
                            onSubmitted: _send,
                            decoration: InputDecoration(
                              hintText: _stagedPhoto != null
                                  ? 'Hỏi về ảnh này (vd: Có dư calo không?) hoặc bấm Gửi...'
                                  : state.mode.shortHint,
                              isDense: true,
                              filled: true,
                              fillColor: theme
                                  .colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(
                          onPressed: state.isThinking
                              ? null
                              : () => _send(_inputCtrl.text),
                          style: IconButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                          ),
                          icon:
                              const Icon(Icons.arrow_upward_rounded, size: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Modern spacious ChatGPT/Gemini-style Welcome Hub shown on a fresh chat.
/// Displays a glowing AI header, natural-language quick-log tip, and a 2-column
/// grid of rich prompt cards tailored to the active specialist [CoachMode].
class _CoachHeroWelcome extends StatelessWidget {
  const _CoachHeroWelcome({
    required this.mode,
    required this.snapshot,
    required this.scoreReport,
    required this.onPromptTap,
    required this.onPhotoTap,
  });

  final CoachMode mode;
  final HealthSnapshot? snapshot;
  final HealthScoreReport? scoreReport;
  final ValueChanged<String> onPromptTap;
  final VoidCallback onPhotoTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = coachModeAccent(mode);
    final prompts = mode.quickPrompts;
    final icons = _promptIcons(mode);
    final name = snapshot?.fullName ?? 'bạn';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hero greeting card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.14),
                  accent.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: 0.24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [accent, accent.withValues(alpha: 0.72)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Icon(
                        coachModeIcon(mode),
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Xin chào $name — mình đã đọc sẵn dữ liệu hôm nay & 7 ngày của bạn.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (scoreReport != null) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => onPromptTap(scoreReport!.recommendedPrompt),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.dividerColor.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.tips_and_updates_rounded,
                              size: 16, color: accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              scoreReport!.topAlert,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              size: 18, color: accent),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),
          Text(
            'Gợi ý nhanh · ${mode.label}',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),

          // Responsive 2-column prompt card grid
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 310;
              final itemWidth = isNarrow
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(prompts.length, (i) {
                  return SizedBox(
                    width: itemWidth,
                    child: InkWell(
                      onTap: () => onPromptTap(prompts[i]),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: theme.dividerColor.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              icons[i % icons.length],
                              size: 18,
                              color: accent,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              prompts[i],
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                height: 1.32,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),

          const SizedBox(height: 12),

          // Smart Agent Capabilities Strip (Natural Log + Photo in Chat)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bolt_rounded, size: 15, color: accent),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Ghi nhật ký tự nhiên & Phân tích ảnh ngay trong chat',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      avatar: const Icon(
                        Icons.water_drop_outlined,
                        size: 14,
                        color: AppColors.water,
                      ),
                      label: const Text(
                        'Vừa uống 350ml nước',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onPromptTap('Vừa uống 350ml nước'),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.ramen_dining_rounded,
                        size: 14,
                        color: AppColors.calories,
                      ),
                      label: const Text(
                        'Trưa nay ăn 1 tô phở bò',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onPromptTap('Trưa nay ăn 1 tô phở bò'),
                    ),
                    ActionChip(
                      avatar: const Icon(
                        Icons.add_a_photo_outlined,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      label: const Text(
                        'Chụp ảnh món ăn',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: onPhotoTap,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<IconData> _promptIcons(CoachMode mode) => switch (mode) {
        CoachMode.general => const [
            Icons.verified_rounded,
            Icons.insights_rounded,
            Icons.flag_rounded,
            Icons.trending_up_rounded,
          ],
        CoachMode.gym => const [
            Icons.fitness_center_rounded,
            Icons.emoji_events_rounded,
            Icons.trending_up_rounded,
            Icons.restaurant_rounded,
          ],
        CoachMode.nutrition => const [
            Icons.lunch_dining_rounded,
            Icons.pie_chart_rounded,
            Icons.savings_outlined,
            Icons.balance_rounded,
          ],
        CoachMode.recovery => const [
            Icons.bedtime_rounded,
            Icons.water_drop_rounded,
            Icons.self_improvement_rounded,
            Icons.schedule_rounded,
          ],
      };
}
