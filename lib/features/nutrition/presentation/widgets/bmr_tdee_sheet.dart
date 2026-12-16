import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/calorie_calculator.dart';

/// Interactive BMR (Mifflin-St Jeor), TDEE & Macro Calculator Sheet.
Future<CaloriePlan?> showBmrTdeeCalculatorSheet(
  BuildContext context, {
  required UserProfile profile,
  required CaloriePlan currentPlan,
}) async {
  var sex = currentPlan.sex;
  var age = currentPlan.age;
  var activity = currentPlan.activityLevel;
  var goalMode = currentPlan.goalMode;
  var macroPreset = currentPlan.macroPreset;

  return showModalBottomSheet<CaloriePlan>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final preview = CalorieCalculator.calculatePlan(
            sex: sex,
            weightKg: profile.weightKg,
            heightCm: profile.heightCm,
            age: age,
            activityLevel: activity,
            goalMode: goalMode,
            macroPreset: macroPreset,
            includeExerciseCalories: currentPlan.includeExerciseCalories,
          );
          final theme = Theme.of(ctx);

          return DraggableScrollableSheet(
            initialChildSize: 0.85,
            minChildSize: 0.55,
            maxChildSize: 0.94,
            expand: false,
            builder: (ctx, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Text(
                  'Tính BMR / TDEE & Macro',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Công thức Mifflin-St Jeor dựa trên ${profile.heightCm.round()} cm · ${profile.weightKg.toStringAsFixed(1)} kg',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _PreviewStat(label: 'BMR', value: '${preview.bmr}'),
                          _PreviewStat(label: 'TDEE', value: '${preview.tdee}'),
                          _PreviewStat(
                            label: 'Mục tiêu',
                            value: '${preview.dailyCalorieTarget}',
                            highlight: true,
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      Text(
                        'Đạm ${preview.proteinTargetG}g · Tinh bột ${preview.carbsTargetG}g · Chất béo ${preview.fatTargetG}g',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Giới tính sinh học',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SegmentedButton<BiologicalSex>(
                  segments: BiologicalSex.values
                      .map((s) => ButtonSegment(value: s, label: Text(s.label)))
                      .toList(),
                  selected: {sex},
                  onSelectionChanged: (s) => setState(() => sex = s.first),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Tuổi',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$age tuổi',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: age.toDouble(),
                  min: 14,
                  max: 75,
                  divisions: 61,
                  onChanged: (v) => setState(() => age = v.round()),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Mức độ vận động hằng ngày',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ...ActivityLevel.values.map(
                  (lvl) {
                    final selected = activity == lvl;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: selected
                            ? AppColors.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text('${lvl.label} (×${lvl.multiplier})'),
                      subtitle: Text(lvl.description),
                      onTap: () => setState(() => activity = lvl),
                    );
                  },
                ),
                const SizedBox(height: 10),
                const Text(
                  'Mục tiêu cân nặng',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: WeightGoalMode.values
                      .map(
                        (g) => ChoiceChip(
                          label: Text(
                            '${g.label} (${g.deltaKcal >= 0 ? "+" : ""}${g.deltaKcal})',
                          ),
                          selected: goalMode == g,
                          onSelected: (_) => setState(() => goalMode = g),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Tỷ lệ Macro (Đạm / Tinh bột / Béo)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: MacroPreset.values
                      .map(
                        (m) => ChoiceChip(
                          label: Text(m.label),
                          selected: macroPreset == m,
                          onSelected: (_) => setState(() => macroPreset = m),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, preview),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    'Áp dụng mục tiêu ${preview.dailyCalorieTarget} kcal',
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _PreviewStat extends StatelessWidget {
  const _PreviewStat({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: highlight ? 22 : 18,
            fontWeight: FontWeight.w900,
            color: highlight ? AppColors.calories : AppColors.primary,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
