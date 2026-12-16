import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class WeeklyWorkoutHeader extends StatelessWidget {
  const WeeklyWorkoutHeader({super.key, required this.stats});

  final WeeklyWorkoutStats stats;

  static const _dayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessionProgress = stats.targetSessions > 0
        ? (stats.sessionsThisWeek / stats.targetSessions).clamp(0.0, 1.0)
        : 0.0;
    final minuteProgress = stats.targetMinutes > 0
        ? (stats.minutesThisWeek / stats.targetMinutes).clamp(0.0, 1.0)
        : 0.0;
    final todayWeekday = DateTime.now().weekday;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mục tiêu tuần này',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${stats.sessionsThisWeek}/${stats.targetSessions} buổi · ${stats.minutesThisWeek}/${stats.targetMinutes} phút · ${stats.caloriesThisWeek} kcal',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.calories.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: AppColors.calories,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${stats.streakDays} ngày',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppColors.calories,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Số buổi (${(sessionProgress * 100).round()}%)',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: sessionProgress,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6),
                        color: AppColors.workout,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thời lượng (${(minuteProgress * 100).round()}%)',
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: minuteProgress,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6),
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (idx) {
                final weekday = idx + 1;
                final active = stats.activeWeekdays.contains(weekday);
                final isToday = weekday == todayWeekday;
                return Column(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active
                            ? AppColors.workout
                            : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.6),
                        border: isToday
                            ? Border.all(color: AppColors.primary, width: 2)
                            : null,
                      ),
                      child: Icon(
                        active ? Icons.check_rounded : Icons.circle,
                        size: active ? 18 : 6,
                        color: active
                            ? Colors.white
                            : theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _dayLabels[idx],
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                        color: isToday
                            ? AppColors.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
