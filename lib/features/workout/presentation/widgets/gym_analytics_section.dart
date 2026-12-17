import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class GymAnalyticsSection extends StatefulWidget {
  const GymAnalyticsSection({super.key, required this.workouts});

  final List<WorkoutLog> workouts;

  @override
  State<GymAnalyticsSection> createState() => _GymAnalyticsSectionState();
}

class _GymAnalyticsSectionState extends State<GymAnalyticsSection> {
  String? _selectedExercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loggedNames = GymAnalyticsEngine.loggedExerciseNames(widget.workouts);
    final prs = GymAnalyticsEngine.personalRecords(widget.workouts);
    final muscleSets = GymAnalyticsEngine.weeklyMuscleSets(widget.workouts);

    final activeExercise =
        loggedNames.contains(_selectedExercise)
            ? _selectedExercise
            : (loggedNames.isNotEmpty ? loggedNames.first : null);
    final points = activeExercise != null
        ? GymAnalyticsEngine.progressionForExercise(
            activeExercise,
            widget.workouts,
          )
        : const <ExerciseProgressPoint>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Weekly Muscle Balance Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cân bằng nhóm cơ tuần này',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Gợi ý: 10 hiệp/nhóm',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...muscleSets.entries.map((entry) {
                  final ratio = (entry.value / 10.0).clamp(0.0, 1.0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 92,
                          child: Text(
                            entry.key,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(6),
                            color: entry.value >= 10
                                ? AppColors.workout
                                : AppColors.primary,
                            backgroundColor: theme
                                .colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 48,
                          child: Text(
                            '${entry.value} hiệp',
                            textAlign: TextAlign.right,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Exercise Progression LineChart
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tiến bộ mức tạ & 1RM theo bài',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                if (activeExercise == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Hoàn thành ít nhất 1 buổi Gym có tạ để xem biểu đồ tiến bộ 1RM và mức tạ theo thời gian!',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    initialValue: activeExercise,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Chọn bài tập',
                    ),
                    items: loggedNames
                        .map(
                          (name) => DropdownMenuItem(
                            value: name,
                            child: Text(
                              name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedExercise = v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 170,
                    child: points.isEmpty
                        ? const Center(child: Text('Chưa có dữ liệu tạ'))
                        : LineChart(
                            LineChartData(
                              gridData: const FlGridData(
                                show: true,
                                drawVerticalLine: false,
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: const AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 36,
                                    getTitlesWidget: (v, meta) => Text(
                                      '${v.round()}',
                                      style: theme.textTheme.labelSmall,
                                    ),
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    interval: points.length > 6
                                        ? (points.length / 4).ceilToDouble()
                                        : 1,
                                    getTitlesWidget: (value, meta) {
                                      if ((value - value.roundToDouble())
                                              .abs() >
                                          0.01) {
                                        return const SizedBox.shrink();
                                      }
                                      final i = value.round();
                                      if (i < 0 || i >= points.length) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          AppDateUtils.shortDayLabel(
                                            points[i].date,
                                          ),
                                          style: theme.textTheme.labelSmall,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  isCurved: true,
                                  color: AppColors.primary,
                                  barWidth: 3,
                                  dotData: const FlDotData(show: true),
                                  spots: List.generate(
                                    points.length,
                                    (i) => FlSpot(
                                      i.toDouble(),
                                      points[i].estimated1RM > 0
                                          ? points[i].estimated1RM
                                          : points[i].maxWeightKg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. Personal Records (PR) Trophy Board
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: AppColors.accent,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Kỷ lục cá nhân (PR · 1RM Epley)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (prs.isEmpty)
                  Text(
                    'Chưa có kỷ lục mức tạ nào. Bắt đầu 1 buổi Gym trong tab Gym để ghi nhận PR đầu tiên!',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  ...prs.take(6).map(
                    (pr) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        pr.exerciseName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${pr.muscleGroup} · Đạt ngày ${AppDateUtils.shortDayLabel(pr.achievedAt)}',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Max ${pr.bestWeightKg.toStringAsFixed(1)} kg',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.workout,
                            ),
                          ),
                          Text(
                            '1RM ~${pr.best1RM.toStringAsFixed(1)} kg',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
