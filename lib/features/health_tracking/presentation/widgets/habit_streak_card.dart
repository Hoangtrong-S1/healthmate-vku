import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/health_tracking/domain/services/habit_streak_calculator.dart';

/// Thẻ "🔥 Chuỗi X ngày" hiển thị ở đầu Dashboard.
class HabitStreakCard extends StatelessWidget {
  const HabitStreakCard({super.key, required this.streak});

  final HabitStreak streak;

  static String formatDays(int days, {required bool coversWindow}) =>
      coversWindow ? '$days+ ngày' : '$days ngày';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasStreak = streak.waterGoalDays > 0;
    final flameColor = hasStreak ? AppColors.calories : theme.disabledColor;

    final title = hasStreak
        ? '🔥 Chuỗi ${formatDays(streak.waterGoalDays, coversWindow: streak.waterStreakCoversWindow)}'
        : '🔥 Bắt đầu chuỗi mới hôm nay';
    final subtitle = hasStreak
        ? (streak.todayWaterGoalMet
            ? 'Uống đủ nước liên tiếp — hôm nay đã đạt!'
            : 'Uống đủ nước liên tiếp — uống thêm để giữ chuỗi')
        : 'Uống đủ mục tiêu nước để thắp lửa chuỗi ngày';

    return Card(
      key: const ValueKey('habit-streak-card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: flameColor.withValues(alpha: isDark ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.local_fire_department_rounded,
                color: flameColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _HistoryDots(history: streak.waterGoalHistory),
                      Text(
                        '📝 ${formatDays(streak.loggingDays, coversWindow: streak.loggingStreakCoversWindow)} ghi nhật ký',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryDots extends StatelessWidget {
  const _HistoryDots({required this.history});

  final List<bool> history;

  @override
  Widget build(BuildContext context) {
    final emptyColor = Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      label: 'Đạt mục tiêu nước ${history.where((d) => d).length}/'
          '${history.length} ngày gần nhất',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < history.length; i++)
            Container(
              width: 10,
              height: 10,
              margin: EdgeInsets.only(right: i == history.length - 1 ? 0 : 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: history[i] ? AppColors.water : emptyColor,
              ),
            ),
        ],
      ),
    );
  }
}
