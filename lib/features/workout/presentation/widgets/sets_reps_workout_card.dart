import 'dart:async';

import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class SetsRepsWorkoutCard extends StatefulWidget {
  const SetsRepsWorkoutCard({
    super.key,
    required this.onFinishSession,
  });

  final Future<void> Function({
    required int durationSeconds,
    required List<LoggedExerciseDetail> exercises,
  }) onFinishSession;

  @override
  State<SetsRepsWorkoutCard> createState() => _SetsRepsWorkoutCardState();
}

class _SetsRepsWorkoutCardState extends State<SetsRepsWorkoutCard> {
  final List<_EditableExercise> _sessionExercises = [
    _EditableExercise.fromItem(WorkoutCatalog.exercises[0]), // Push-up
    _EditableExercise.fromItem(WorkoutCatalog.exercises[2]), // Squat
  ];

  int _defaultRestSeconds = 60;
  int _restRemaining = 0;
  Timer? _restTimer;

  DateTime? _startedAt;

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  void _startRestCountdown(int seconds) {
    _restTimer?.cancel();
    setState(() => _restRemaining = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_restRemaining > 1) {
          _restRemaining--;
        } else {
          _restRemaining = 0;
          _restTimer?.cancel();
        }
      });
    });
  }

  void _skipRest() {
    _restTimer?.cancel();
    setState(() => _restRemaining = 0);
  }

  Future<void> _openExercisePicker() async {
    String group = 'Tất cả';
    final picked = await showModalBottomSheet<ExerciseItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = group == 'Tất cả'
              ? WorkoutCatalog.exercises
              : WorkoutCatalog.exercises
                  .where((e) => e.muscleGroup == group)
                  .toList();
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.9,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Thư viện bài tập',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: WorkoutCatalog.muscleGroups.length,
                    separatorBuilder: (c, i) => const SizedBox(width: 8),
                    itemBuilder: (c, i) {
                      final g = WorkoutCatalog.muscleGroups[i];
                      return ChoiceChip(
                        label: Text(g),
                        selected: group == g,
                        onSelected: (_) => setModalState(() => group = g),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filtered.length,
                    itemBuilder: (c, i) {
                      final ex = filtered[i];
                      return ListTile(
                        title: Text(
                          ex.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${ex.muscleGroup} · ${ex.description}'),
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: () => Navigator.pop(ctx, ex),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (picked != null) {
      setState(() {
        _sessionExercises.add(_EditableExercise.fromItem(picked));
      });
    }
  }

  Future<void> _finish() async {
    final completed = _sessionExercises
        .map(
          (e) => LoggedExerciseDetail(
            exerciseName: e.name,
            muscleGroup: e.muscleGroup,
            sets: List<ExerciseSetEntry>.from(e.sets),
          ),
        )
        .where((e) => e.completedSets > 0)
        .toList();

    if (completed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy tick hoàn thành ít nhất 1 hiệp trước khi lưu!'),
        ),
      );
      return;
    }

    _skipRest();
    final elapsed = _startedAt != null
        ? DateTime.now().difference(_startedAt!).inSeconds.clamp(60, 14400)
        : completed.fold<int>(0, (s, e) => s + e.completedSets * 90);

    await widget.onFinishSession(
      durationSeconds: elapsed,
      exercises: completed,
    );

    if (mounted) {
      setState(() {
        _startedAt = null;
        for (final ex in _sessionExercises) {
          for (var i = 0; i < ex.sets.length; i++) {
            ex.sets[i] = ex.sets[i].copyWith(completed: false);
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalDoneSets = _sessionExercises.fold<int>(
      0,
      (s, e) => s + e.sets.where((set) => set.completed).length,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_restRemaining > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              color: AppColors.water.withValues(alpha: 0.14),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.timer_rounded, color: AppColors.water),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nghỉ giữa hiệp: ${_restRemaining}s',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.water,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _restRemaining += 15),
                      child: const Text('+15s'),
                    ),
                    TextButton(
                      onPressed: _skipRest,
                      child: const Text('Bỏ qua'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Nghỉ giữa hiệp mặc định:',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    ...[30, 60, 90].map(
                      (sec) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text('${sec}s'),
                          selected: _defaultRestSeconds == sec,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) =>
                              setState(() => _defaultRestSeconds = sec),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ..._sessionExercises.asMap().entries.map((entry) {
          final exIdx = entry.key;
          final ex = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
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
                                ex.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                ex.muscleGroup,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: _sessionExercises.length > 1
                              ? () => setState(
                                    () => _sessionExercises.removeAt(exIdx),
                                  )
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...ex.sets.asMap().entries.map((setEntry) {
                      final sIdx = setEntry.key;
                      final s = setEntry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 52,
                              child: Text(
                                'Hiệp ${s.setNumber}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _CompactCounter(
                                label: '${s.reps} lần',
                                onDec: s.reps > 1
                                    ? () => setState(() {
                                          ex.sets[sIdx] =
                                              s.copyWith(reps: s.reps - 1);
                                        })
                                    : null,
                                onInc: () => setState(() {
                                  ex.sets[sIdx] = s.copyWith(reps: s.reps + 1);
                                }),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _CompactCounter(
                                label: '${s.weightKg.toStringAsFixed(0)} kg',
                                onDec: s.weightKg >= 2
                                    ? () => setState(() {
                                          ex.sets[sIdx] = s.copyWith(
                                            weightKg: s.weightKg - 2,
                                          );
                                        })
                                    : null,
                                onInc: () => setState(() {
                                  ex.sets[sIdx] =
                                      s.copyWith(weightKg: s.weightKg + 2);
                                }),
                              ),
                            ),
                            Checkbox(
                              value: s.completed,
                              activeColor: AppColors.workout,
                              onChanged: (checked) {
                                final isDone = checked ?? false;
                                setState(() {
                                  _startedAt ??= DateTime.now();
                                  ex.sets[sIdx] =
                                      s.copyWith(completed: isDone);
                                });
                                if (isDone) {
                                  _startRestCountdown(_defaultRestSeconds);
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          final last = ex.sets.last;
                          setState(() {
                            ex.sets.add(
                              ExerciseSetEntry(
                                setNumber: ex.sets.length + 1,
                                reps: last.reps,
                                weightKg: last.weightKg,
                              ),
                            );
                          });
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Thêm hiệp'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _openExercisePicker,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Thêm bài tập'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _finish,
                icon: const Icon(Icons.check_rounded),
                label: Text('Hoàn tất ($totalDoneSets hiệp)'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EditableExercise {
  _EditableExercise({
    required this.name,
    required this.muscleGroup,
    required this.sets,
  });

  factory _EditableExercise.fromItem(ExerciseItem item) {
    return _EditableExercise(
      name: item.name,
      muscleGroup: item.muscleGroup,
      sets: List.generate(
        item.defaultSets,
        (i) => ExerciseSetEntry(
          setNumber: i + 1,
          reps: item.defaultReps,
          weightKg: item.id == 'bench_press' ? 12 : 0,
        ),
      ),
    );
  }

  final String name;
  final String muscleGroup;
  final List<ExerciseSetEntry> sets;
}

class _CompactCounter extends StatelessWidget {
  const _CompactCounter({
    required this.label,
    required this.onDec,
    required this.onInc,
  });

  final String label;
  final VoidCallback? onDec;
  final VoidCallback? onInc;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.45),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          InkWell(
            onTap: onDec,
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.remove, size: 15),
            ),
          ),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          InkWell(
            onTap: onInc,
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.add, size: 15),
            ),
          ),
        ],
      ),
    );
  }
}
