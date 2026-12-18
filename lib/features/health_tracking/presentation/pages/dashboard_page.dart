import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/domain/services/habit_streak_calculator.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/habit_streak_card.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/weekly_bar_chart.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.onJumpToTab});

  final ValueChanged<int> onJumpToTab;

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthCubit>().currentProfile;
    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final cupMl = context.watch<WaterCupCubit>().state;

    return BlocBuilder<HealthCubit, HealthState>(
      builder: (context, state) {
        final summary = state.summary;
        final waterMl = summary?.waterMl ?? 0;
        final sleepHours = summary?.sleepHours ?? 0;
        final kcalIn = summary?.caloriesIntake ?? 0;
        final workoutMin = summary?.workoutMinutes ?? 0;
        final kcalOut = summary?.caloriesBurned ?? 0;
        final weightKg = summary?.latestWeightKg ?? profile.weightKg;
        final pendingSync = summary?.pendingSyncCount ?? 0;
        final streak = HabitStreakCalculator.fromTrends(
          waterTrend: state.waterTrend,
          sleepTrend: state.sleepTrend,
          waterGoalMl: profile.dailyWaterGoalMl,
        );

        return RefreshIndicator(
          onRefresh: () =>
              context.read<HealthCubit>().loadDashboard(profile.id),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              _GreetingHeader(profile: profile, pendingSync: pendingSync),
              const SizedBox(height: 12),
              HabitStreakCard(streak: streak),
              const SizedBox(height: 12),
              _WaterCard(
                waterMl: waterMl,
                goalMl: profile.dailyWaterGoalMl,
                cupMl: cupMl,
                onQuickAdd: (ml) => context
                    .read<HealthCubit>()
                    .logWater(userId: profile.id, amountMl: ml),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.bedtime_rounded,
                      color: AppColors.sleep,
                      title: 'Giấc ngủ',
                      value: '${sleepHours.toStringAsFixed(1)}h',
                      subtitle:
                          'Mục tiêu ${profile.dailySleepGoalHours.toStringAsFixed(1)}h',
                      progress: profile.dailySleepGoalHours > 0
                          ? (sleepHours / profile.dailySleepGoalHours)
                              .clamp(0.0, 1.0)
                          : 0,
                      onTap: () => _showSleepSheet(context, profile),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.monitor_weight_rounded,
                      color: AppColors.weight,
                      title: 'Cân nặng',
                      value: '${weightKg.toStringAsFixed(1)} kg',
                      subtitle:
                          'Mục tiêu ${profile.targetWeightKg.toStringAsFixed(1)} kg',
                      progress: 1.0,
                      onTap: () =>
                          _showWeightSheet(context, profile, weightKg),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.restaurant_rounded,
                      color: AppColors.calories,
                      title: 'Dinh dưỡng',
                      value: '$kcalIn kcal',
                      subtitle: 'Mục tiêu ${profile.dailyCalorieGoal} kcal',
                      progress: profile.dailyCalorieGoal > 0
                          ? (kcalIn / profile.dailyCalorieGoal).clamp(0.0, 1.0)
                          : 0,
                      onTap: () => onJumpToTab(1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricTile(
                      icon: Icons.fitness_center_rounded,
                      color: AppColors.workout,
                      title: 'Vận động',
                      value: '$workoutMin phút',
                      subtitle: 'Đốt ~$kcalOut kcal',
                      progress: (workoutMin / 45.0).clamp(0.0, 1.0),
                      onTap: () => onJumpToTab(2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              WeeklyBarChart(
                title: 'Xu hướng nước uống 7 ngày',
                unit: 'ml',
                points: state.waterTrend,
                barColor: AppColors.water,
                goalValue: profile.dailyWaterGoalMl.toDouble(),
              ),
              const SizedBox(height: 12),
              WeeklyBarChart(
                title: 'Xu hướng giấc ngủ 7 ngày',
                unit: 'giờ',
                points: state.sleepTrend,
                barColor: AppColors.sleep,
                goalValue: profile.dailySleepGoalHours,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showSleepSheet(
    BuildContext context,
    UserProfile profile,
  ) async {
    double hours = 7.5;
    int quality = 4;
    final healthCubit = context.read<HealthCubit>();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ghi nhận giấc ngủ',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  Text('Thời lượng: ${hours.toStringAsFixed(1)} giờ'),
                  Slider(
                    value: hours,
                    min: 1.0,
                    max: 14.0,
                    divisions: 26,
                    onChanged: (v) => setState(() => hours = v),
                  ),
                  const SizedBox(height: 8),
                  Text('Chất lượng giấc ngủ: $quality / 5'),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (i) {
                      final star = i + 1;
                      return IconButton(
                        onPressed: () => setState(() => quality = star),
                        icon: Icon(
                          star <= quality
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: AppColors.accent,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      healthCubit.logSleep(
                        userId: profile.id,
                        durationHours: hours,
                        quality: quality,
                      );
                    },
                    child: const Text('Lưu giấc ngủ'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showWeightSheet(
    BuildContext context,
    UserProfile profile,
    double initialWeight,
  ) async {
    final ctrl = TextEditingController(text: initialWeight.toStringAsFixed(1));
    final healthCubit = context.read<HealthCubit>();
    final authCubit = context.read<AuthCubit>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Cập nhật cân nặng',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Cân nặng (kg)',
                  suffixText: 'kg',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final parsed = double.tryParse(ctrl.text.trim());
                  if (parsed == null || parsed < 20 || parsed > 300) return;
                  Navigator.pop(ctx);
                  healthCubit.logWeight(userId: profile.id, weightKg: parsed);
                  authCubit.saveProfile(profile.copyWith(weightKg: parsed));
                },
                child: const Text('Lưu cân nặng'),
              ),
            ],
          ),
        );
      },
    );
    Future<void>.delayed(const Duration(milliseconds: 500), ctrl.dispose);
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({
    required this.profile,
    required this.pendingSync,
  });

  final UserProfile profile;
  final int pendingSync;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Xin chào, ${profile.fullName}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'BMI ${profile.bmi.toStringAsFixed(1)} · ${profile.bmiCategory}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Chip(
          avatar: Icon(
            pendingSync > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done,
            size: 16,
            color: pendingSync > 0 ? AppColors.warning : AppColors.success,
          ),
          label: Text(
            pendingSync > 0 ? '$pendingSync chờ đồng bộ' : 'Đã đồng bộ',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({
    required this.waterMl,
    required this.goalMl,
    required this.cupMl,
    required this.onQuickAdd,
  });

  final int waterMl;
  final int goalMl;
  final int cupMl;
  final ValueChanged<int> onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = goalMl > 0 ? (waterMl / goalMl).clamp(0.0, 1.0) : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.water.withValues(alpha: 0.14),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    color: AppColors.water,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nước uống hôm nay',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$waterMl / $goalMl ml (${(progress * 100).round()}%)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
              color: AppColors.water,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onQuickAdd(cupMl),
                    child: Text('+$cupMl ml'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => onQuickAdd(cupMl * 2),
                    child: Text('+${cupMl * 2} ml'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.progress,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                borderRadius: BorderRadius.circular(6),
                color: color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
