import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';

class WeeklyBarChart extends StatelessWidget {
  const WeeklyBarChart({
    super.key,
    required this.title,
    required this.unit,
    required this.points,
    required this.barColor,
    required this.goalValue,
  });

  final String title;
  final String unit;
  final List<DailyTrendPoint> points;
  final Color barColor;
  final double goalValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxData = points.fold<double>(
      goalValue,
      (prev, e) => e.value > prev ? e.value : prev,
    );
    final maxY = (maxData * 1.2).clamp(1.0, double.infinity);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Mục tiêu: ${goalValue.toStringAsFixed(goalValue >= 100 ? 0 : 1)} $unit',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 170,
              child: points.isEmpty
                  ? const Center(child: Text('Chưa có dữ liệu 7 ngày gần nhất'))
                  : BarChart(
                      BarChartData(
                        maxY: maxY,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: maxY / 4,
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final idx = value.toInt();
                                if (idx < 0 || idx >= points.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    AppDateUtils.shortDayLabel(
                                      points[idx].date,
                                    ),
                                    style: theme.textTheme.labelSmall,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(points.length, (i) {
                          return BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: points[i].value,
                                color: barColor,
                                width: 18,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
