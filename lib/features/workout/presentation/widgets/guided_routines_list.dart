import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class GuidedRoutinesList extends StatelessWidget {
  const GuidedRoutinesList({
    super.key,
    required this.onStartRoutine,
  });

  final ValueChanged<GuidedRoutine> onStartRoutine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final routines = WorkoutCatalog.routines;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: routines.map((routine) {
        final badgeColor = switch (routine.activityType) {
          'HIIT' => AppColors.calories,
          'Yoga' => AppColors.sleep,
          _ => AppColors.workout,
        };

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${routine.activityType} · ${routine.level}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${routine.estimatedMinutes} phút · ${routine.exercises.length} bài',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    routine.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    routine.subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: routine.exercises
                        .take(4)
                        .map(
                          (e) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              e.name,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => onStartRoutine(routine),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 44),
                      backgroundColor: badgeColor,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Bắt đầu gói tập'),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
