import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';

class NetCalorieCard extends StatelessWidget {
  const NetCalorieCard({
    super.key,
    required this.state,
    required this.onOpenCalculator,
    required this.onToggleIncludeExercise,
  });

  final NutritionState state;
  final VoidCallback onOpenCalculator;
  final ValueChanged<bool> onToggleIncludeExercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = state.caloriePlan;
    final effectiveGoal = state.effectiveGoal;
    final remaining = state.remainingCalories;
    final isOver = remaining < 0;
    final progress = effectiveGoal > 0
        ? (state.totalCalories / effectiveGoal).clamp(0.0, 1.0)
        : 0.0;
    final ringColor = isOver ? AppColors.error : AppColors.calories;

    final pKcal = state.totalProtein * 4;
    final cKcal = state.totalCarbs * 4;
    final fKcal = state.totalFat * 9;
    final macroKcalTotal = pKcal + cKcal + fKcal;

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
                        'Cân bằng Calo (Net)',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'BMR ${plan.bmr} · TDEE ${plan.tdee} · ${plan.goalMode.label}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onOpenCalculator,
                  icon: const Icon(Icons.calculate_outlined, size: 17),
                  label: const Text('BMR/TDEE'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 118,
                  height: 118,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 11,
                          backgroundColor: ringColor.withValues(alpha: 0.14),
                          color: ringColor,
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${remaining.abs()}',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: ringColor,
                            ),
                          ),
                          Text(
                            isOver ? 'Vượt kcal' : 'Còn lại',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      _FormulaRow(
                        label: 'Mục tiêu gốc',
                        value: '${plan.dailyCalorieTarget} kcal',
                        color: theme.colorScheme.onSurface,
                      ),
                      const SizedBox(height: 6),
                      _FormulaRow(
                        label: '− Đã nạp',
                        value: '${state.totalCalories} kcal',
                        color: AppColors.calories,
                      ),
                      const SizedBox(height: 6),
                      _FormulaRow(
                        label: '+ Tập luyện',
                        value: plan.includeExerciseCalories
                            ? '${state.burnedCalories} kcal'
                            : 'Tắt (${state.burnedCalories})',
                        color: AppColors.workout,
                      ),
                      const Divider(height: 16),
                      _FormulaRow(
                        label: '= Ngân sách',
                        value: '$effectiveGoal kcal',
                        color: AppColors.primary,
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Cộng lại calo đốt từ Tập luyện',
                style: TextStyle(fontSize: 13),
              ),
              value: plan.includeExerciseCalories,
              onChanged: onToggleIncludeExercise,
            ),
            const Divider(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      _MacroBar(
                        label: 'Đạm (Protein)',
                        current: state.totalProtein,
                        target: plan.proteinTargetG,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 8),
                      _MacroBar(
                        label: 'Tinh bột (Carbs)',
                        current: state.totalCarbs,
                        target: plan.carbsTargetG,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(height: 8),
                      _MacroBar(
                        label: 'Chất béo (Fat)',
                        current: state.totalFat,
                        target: plan.fatTargetG,
                        color: AppColors.accent,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 82,
                  height: 82,
                  child: macroKcalTotal > 0
                      ? PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 22,
                            sections: [
                              PieChartSectionData(
                                value: pKcal,
                                color: AppColors.primary,
                                showTitle: false,
                                radius: 16,
                              ),
                              PieChartSectionData(
                                value: cKcal,
                                color: AppColors.secondary,
                                showTitle: false,
                                radius: 16,
                              ),
                              PieChartSectionData(
                                value: fKcal,
                                color: AppColors.accent,
                                showTitle: false,
                                radius: 16,
                              ),
                            ],
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.dividerColor.withValues(alpha: 0.3),
                              width: 10,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Macro',
                            style: theme.textTheme.labelSmall,
                          ),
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

class _FormulaRow extends StatelessWidget {
  const _FormulaRow({
    required this.label,
    required this.value,
    required this.color,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
  });

  final String label;
  final double current;
  final int target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${current.round()} / ${target}g',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        LinearProgressIndicator(
          value: ratio,
          minHeight: 6,
          borderRadius: BorderRadius.circular(6),
          color: color,
          backgroundColor: color.withValues(alpha: 0.14),
        ),
      ],
    );
  }
}
