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
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/active_gym_session_page.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/post_workout_sheet.dart';

class AiCoachPage extends StatefulWidget {
  const AiCoachPage({super.key});

  @override
  State<AiCoachPage> createState() => _AiCoachPageState();
}

class _AiCoachPageState extends State<AiCoachPage> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _scoreExpanded = true;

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

  void _send(String text) {
    final healthState = context.read<HealthCubit>().state;
    final nutritionState = _tryReadNutritionState(context);
    final snapshot = _buildRichSnapshot(healthState, nutritionState);
    if (snapshot == null) return;

    _inputCtrl.clear();
    if (_scoreExpanded && text.trim().isNotEmpty) {
      setState(() => _scoreExpanded = false);
    }
    context.read<AiCoachCubit>().sendMessage(prompt: text, snapshot: snapshot);
  }

  Future<void> _executeAction(CoachAction action) async {
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile == null) return;

    switch (action.type) {
      case CoachActionType.addWater:
        final ml = int.tryParse(action.payload) ?? 250;
        await context.read<HealthCubit>().logWater(
              userId: profile.id,
              amountMl: ml,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã ghi nhanh +$ml ml nước từ AI Coach 💧')),
        );

      case CoachActionType.addFood:
        final food = VietnameseFoodCatalog.items
            .where((f) => f.id == action.payload)
            .firstOrNull;
        if (food == null) return;
        final hour = DateTime.now().hour;
        final mealType = hour < 10
            ? MealType.breakfast
            : (hour < 15
                ? MealType.lunch
                : (hour < 21 ? MealType.dinner : MealType.snack));
        await context.read<NutritionCubit>().addMeal(
              userId: profile.id,
              mealType: mealType,
              facts: food.toScaledFacts(1.0),
            );
        if (!mounted) return;
        await context.read<HealthCubit>().loadDashboard(profile.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã thêm "${food.name}" (${food.calories} kcal) vào ${mealType.label} 🍽️',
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
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
            );
          }
        });
      },
      builder: (context, state) {
        final lastAiIndex = state.messages.lastIndexWhere((m) => !m.isUser);

        return Column(
          children: [
            // 1. Collapsible Health & Readiness Score Header
            if (scoreReport != null)
              CoachScoreBanner(
                report: scoreReport,
                expanded: _scoreExpanded,
                onToggleExpand: () =>
                    setState(() => _scoreExpanded = !_scoreExpanded),
                onTapAlert: () => _send(scoreReport.recommendedPrompt),
              ),

            // 2. Specialist Coach Mode Bar + Reset Conversation
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: CoachMode.values.map((m) {
                          final selected = state.mode == m;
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
                                ),
                              ),
                              avatar: Icon(
                                _modeIcon(m),
                                size: 15,
                                color: selected
                                    ? AppColors.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              selected: selected,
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
                      setState(() => _scoreExpanded = true);
                    },
                  ),
                ],
              ),
            ),

            // 3. Mode-Aware Quick Prompt Suggestions
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                itemCount: state.mode.quickPrompts.length,
                separatorBuilder: (c, i) => const SizedBox(width: 6),
                itemBuilder: (c, i) {
                  final prompt = state.mode.quickPrompts[i];
                  return ActionChip(
                    label: Text(prompt, style: const TextStyle(fontSize: 11.5)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _send(prompt),
                  );
                },
              ),
            ),

            // 4. Rich Conversation Feed
            Expanded(
              child: ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                itemCount: state.messages.length + (state.isThinking ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= state.messages.length) {
                    return CoachThinkingBubble(mode: state.mode);
                  }
                  final msg = state.messages[index];
                  return CoachMessageBubble(
                    message: msg,
                    isLatestAi: !msg.isUser && index == lastAiIndex,
                    onActionTap: _executeAction,
                    onFollowUpTap: _send,
                  );
                },
              ),
            ),

            // 5. Mode-Aware Chat Composer
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: theme.dividerColor.withValues(alpha: 0.25),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: _send,
                        decoration: InputDecoration(
                          hintText: state.mode.shortHint,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: state.isThinking
                          ? null
                          : () => _send(_inputCtrl.text),
                      icon: const Icon(Icons.send_rounded),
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

  IconData _modeIcon(CoachMode mode) => switch (mode) {
        CoachMode.general => Icons.auto_awesome_rounded,
        CoachMode.gym => Icons.fitness_center_rounded,
        CoachMode.nutrition => Icons.restaurant_rounded,
        CoachMode.recovery => Icons.bedtime_rounded,
      };
}
