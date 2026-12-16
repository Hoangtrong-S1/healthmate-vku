import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

class MealSectionCard extends StatelessWidget {
  const MealSectionCard({
    super.key,
    required this.mealType,
    required this.budgetKcal,
    required this.meals,
    required this.onAddForMeal,
    required this.onDeleteMeal,
  });

  final MealType mealType;
  final int budgetKcal;
  final List<MealLog> meals;
  final VoidCallback onAddForMeal;
  final ValueChanged<MealLog> onDeleteMeal;

  IconData get _icon => switch (mealType) {
        MealType.breakfast => Icons.wb_sunny_outlined,
        MealType.lunch => Icons.lunch_dining_outlined,
        MealType.dinner => Icons.nights_stay_outlined,
        MealType.snack => Icons.cookie_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = meals.fold<int>(0, (s, m) => s + m.calories);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.calories.withValues(alpha: 0.12),
                  child: Icon(_icon, size: 19, color: AppColors.calories),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mealType.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '$total / ~$budgetKcal kcal',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: total > budgetKcal
                              ? AppColors.warning
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: onAddForMeal,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  tooltip: 'Thêm vào ${mealType.label}',
                ),
              ],
            ),
            if (meals.isNotEmpty) ...[
              const Divider(height: 16),
              ...meals.map(
                (m) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'P:${m.proteinG.round()}g · C:${m.carbsG.round()}g · F:${m.fatG.round()}g · ${AppDateUtils.timeLabel(m.loggedAt)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${m.calories} kcal',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      IconButton(
                        onPressed: () => onDeleteMeal(m),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
