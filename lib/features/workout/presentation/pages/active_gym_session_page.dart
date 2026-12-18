import 'dart:async';

import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/gym_sheets.dart';

class ActiveGymSessionResult {
  const ActiveGymSessionResult({
    required this.title,
    required this.durationSeconds,
    required this.exercises,
    required this.newPrBadges,
  });

  final String title;
  final int durationSeconds;
  final List<LoggedExerciseDetail> exercises;
  final List<String> newPrBadges;
}

/// Full-Screen Active Gym Session modeled after Strong / Hevy:
/// - Top live HUD: elapsed duration, total tonnage Volume (kg), completed sets
/// - Per-exercise Previous session reference column for Progressive Overload
/// - Tappable Set Type badge (N / W / D / F)
/// - Floating bottom Rest Countdown timer (-15s / +15s / Skip)
class ActiveGymSessionPage extends StatefulWidget {
  const ActiveGymSessionPage({
    super.key,
    required this.sessionTitle,
    required this.initialExercises,
    required this.history,
  });

  final String sessionTitle;
  final List<ExerciseItem> initialExercises;
  final List<WorkoutLog> history;

  @override
  State<ActiveGymSessionPage> createState() => _ActiveGymSessionPageState();
}

class _ActiveGymSessionPageState extends State<ActiveGymSessionPage> {
  late final List<_ActiveExerciseState> _exercises;
  late Timer _sessionTimer;
  int _elapsedSeconds = 0;

  int _defaultRestSeconds = 90;
  int _restRemaining = 0;
  Timer? _restTimer;

  @override
  void initState() {
    super.initState();
    _exercises = widget.initialExercises
        .map((item) => _ActiveExerciseState.fromItem(item, widget.history))
        .toList();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  @override
  void dispose() {
    _sessionTimer.cancel();
    _restTimer?.cancel();
    super.dispose();
  }

  double get _totalVolumeKg => _exercises.fold(
        0.0,
        (sum, ex) => sum + ex.sets.fold(0.0, (s, set) => s + set.volume),
      );

  int get _completedSets => _exercises.fold(
        0,
        (sum, ex) => sum + ex.sets.where((s) => s.completed).length,
      );

  void _startRest(int seconds) {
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

  void _cancelRest() {
    _restTimer?.cancel();
    setState(() => _restRemaining = 0);
  }

  String _formatClock(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _addExercise() async {
    final picked = await showGymExerciseLibrarySheet(
      context,
      history: widget.history,
      pickMode: true,
    );
    if (picked != null && mounted) {
      setState(() {
        _exercises.add(_ActiveExerciseState.fromItem(picked, widget.history));
      });
    }
  }

  Future<void> _editSetDialog(_ActiveExerciseState ex, int setIdx) async {
    final cur = ex.sets[setIdx];
    final updated = await showDialog<ExerciseSetEntry>(
      context: context,
      builder: (_) => _EditSetDialog(
        exerciseName: ex.item.name,
        entry: cur,
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        ex.sets[setIdx] = updated;
      });
    }
  }

  void _finishSession() {
    final completed = _exercises
        .map(
          (e) => LoggedExerciseDetail(
            exerciseName: e.item.name,
            muscleGroup: e.item.muscleGroup,
            sets: List<ExerciseSetEntry>.from(e.sets),
          ),
        )
        .where((e) => e.completedSets > 0)
        .toList();

    if (completed.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy tick hoàn thành ít nhất 1 hiệp trước khi kết thúc!'),
        ),
      );
      return;
    }

    final prs = GymAnalyticsEngine.detectNewPrBadges(completed, widget.history);
    Navigator.pop(
      context,
      ActiveGymSessionResult(
        title: widget.sessionTitle,
        durationSeconds: _elapsedSeconds.clamp(60, 14400),
        exercises: completed,
        newPrBadges: prs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sessionTitle),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: _finishSession,
              style: FilledButton.styleFrom(
                minimumSize: const Size(86, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: AppColors.workout,
              ),
              child: const Text('Hoàn tất'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live Top HUD (Duration · Volume · Sets · Rest default)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.25),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _HudMetric(
                  label: 'Thời gian',
                  value: _formatClock(_elapsedSeconds),
                  color: AppColors.primary,
                ),
                _HudMetric(
                  label: 'Volume',
                  value: '${_totalVolumeKg.round()} kg',
                  color: AppColors.calories,
                ),
                _HudMetric(
                  label: 'Hiệp xong',
                  value: '$_completedSets',
                  color: AppColors.workout,
                ),
                PopupMenuButton<int>(
                  initialValue: _defaultRestSeconds,
                  onSelected: (sec) => setState(() => _defaultRestSeconds = sec),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 30, child: Text('Nghỉ 30 giây')),
                    PopupMenuItem(value: 60, child: Text('Nghỉ 60 giây')),
                    PopupMenuItem(value: 90, child: Text('Nghỉ 90 giây')),
                    PopupMenuItem(value: 120, child: Text('Nghỉ 120 giây')),
                  ],
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.timer_outlined, size: 15),
                    label: Text(
                      '${_defaultRestSeconds}s',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              children: [
                if (_exercises.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Chưa có bài tập nào. Bấm "+ Thêm bài tập" bên dưới để chọn từ thư viện ${WorkoutCatalog.exercises.length} bài Gym!',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ..._exercises.asMap().entries.map((entry) {
                  final exIdx = entry.key;
                  final ex = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ExerciseSessionCard(
                      exerciseState: ex,
                      onOpenGuide: () => showExerciseGuideSheet(
                        context,
                        exercise: ex.item,
                        history: widget.history,
                      ),
                      onRemoveExercise: () =>
                          setState(() => _exercises.removeAt(exIdx)),
                      onCycleSetType: (sIdx) => setState(() {
                        final s = ex.sets[sIdx];
                        ex.sets[sIdx] = s.copyWith(setType: s.setType.next);
                      }),
                      onTapEditSet: (sIdx) => _editSetDialog(ex, sIdx),
                      onAdjustWeight: (sIdx, delta) => setState(() {
                        final s = ex.sets[sIdx];
                        ex.sets[sIdx] = s.copyWith(
                          weightKg: (s.weightKg + delta).clamp(0.0, 500.0).toDouble(),
                        );
                      }),
                      onToggleDone: (sIdx, checked) {
                        setState(() {
                          ex.sets[sIdx] =
                              ex.sets[sIdx].copyWith(completed: checked);
                        });
                        if (checked) _startRest(_defaultRestSeconds);
                      },
                      onAddSet: () {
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
                    ),
                  );
                }),
                OutlinedButton.icon(
                  onPressed: _addExercise,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Thêm bài tập từ thư viện'),
                ),
              ],
            ),
          ),
          // Floating Rest Timer Bar at bottom
          if (_restRemaining > 0)
            SafeArea(
              top: false,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: AppColors.water,
                child: Row(
                  children: [
                    const Icon(Icons.timer_rounded, color: Colors.white),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nghỉ giữa hiệp: ${_formatClock(_restRemaining)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _restRemaining = (_restRemaining - 15).clamp(5, 600),
                      ),
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('-15s'),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _restRemaining += 15),
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('+15s'),
                    ),
                    TextButton(
                      onPressed: _cancelRest,
                      style: TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('Bỏ qua'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActiveExerciseState {
  _ActiveExerciseState({
    required this.item,
    required this.previousSets,
    required this.sets,
  });

  factory _ActiveExerciseState.fromItem(
    ExerciseItem item,
    List<WorkoutLog> history,
  ) {
    final prev = GymAnalyticsEngine.lastSessionSets(item.name, history);
    final setCount = prev.isNotEmpty ? prev.length : item.defaultSets;
    final sets = List.generate(setCount, (i) {
      final ref = i < prev.length ? prev[i] : null;
      return ExerciseSetEntry(
        setNumber: i + 1,
        reps: ref?.reps ?? item.defaultReps,
        weightKg: ref?.weightKg ?? item.defaultWeightKg,
      );
    });
    return _ActiveExerciseState(item: item, previousSets: prev, sets: sets);
  }

  final ExerciseItem item;
  final List<ExerciseSetEntry> previousSets;
  final List<ExerciseSetEntry> sets;
}

class _ExerciseSessionCard extends StatelessWidget {
  const _ExerciseSessionCard({
    required this.exerciseState,
    required this.onOpenGuide,
    required this.onRemoveExercise,
    required this.onCycleSetType,
    required this.onTapEditSet,
    required this.onAdjustWeight,
    required this.onToggleDone,
    required this.onAddSet,
  });

  final _ActiveExerciseState exerciseState;
  final VoidCallback onOpenGuide;
  final VoidCallback onRemoveExercise;
  final ValueChanged<int> onCycleSetType;
  final ValueChanged<int> onTapEditSet;
  final void Function(int setIdx, double delta) onAdjustWeight;
  final void Function(int setIdx, bool checked) onToggleDone;
  final VoidCallback onAddSet;

  Color _typeColor(SetType type) => switch (type) {
        SetType.warmup => AppColors.accent,
        SetType.dropset => AppColors.secondary,
        SetType.failure => AppColors.error,
        SetType.normal => AppColors.primary,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ex = exerciseState.item;
    final exVol =
        exerciseState.sets.fold<double>(0, (s, set) => s + set.volume);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onOpenGuide,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ex.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          '${ex.muscleGroup} · ${ex.equipment}${exVol > 0 ? " · Vol ${exVol.round()} kg" : ""}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hướng dẫn kỹ thuật',
                  onPressed: onOpenGuide,
                  icon: const Icon(Icons.info_outline_rounded, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: 'Bỏ bài này',
                  onPressed: onRemoveExercise,
                  icon: const Icon(Icons.close_rounded, size: 19),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Column headers (Strong/Hevy style)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  const SizedBox(
                    width: 40,
                    child: Text(
                      'HIỆP',
                      style:
                          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Expanded(
                    flex: 2,
                    child: Text(
                      'LẦN TRƯỚC',
                      style:
                          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Expanded(
                    flex: 3,
                    child: Text(
                      'TẠ × REPS (bấm sửa)',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(
                    width: 40,
                    child: Center(
                      child: Icon(Icons.check_rounded, size: 15),
                    ),
                  ),
                ],
              ),
            ),
            ...exerciseState.sets.asMap().entries.map((entry) {
              final sIdx = entry.key;
              final s = entry.value;
              final prev = sIdx < exerciseState.previousSets.length
                  ? exerciseState.previousSets[sIdx]
                  : null;
              final typeColor = _typeColor(s.setType);

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: BoxDecoration(
                  color: s.completed
                      ? AppColors.workout.withValues(alpha: 0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    // Tappable Set Type badge
                    InkWell(
                      onTap: () => onCycleSetType(sIdx),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 34,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s.setType == SetType.normal
                              ? '${s.setNumber}'
                              : s.setType.code,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            color: typeColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Previous session column
                    Expanded(
                      flex: 2,
                      child: Text(
                        prev?.compactLabel ?? '—',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Weight x Reps editable pill with quick +/- 2.5kg
                    Expanded(
                      flex: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          InkWell(
                            onTap: () => onAdjustWeight(sIdx, -2.5),
                            borderRadius: BorderRadius.circular(6),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.remove, size: 15),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => onTapEditSet(sIdx),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 4,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: theme
                                      .colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.55),
                                ),
                                child: Text(
                                  s.compactLabel,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => onAdjustWeight(sIdx, 2.5),
                            borderRadius: BorderRadius.circular(6),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.add, size: 15),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Checkbox(
                        value: s.completed,
                        activeColor: AppColors.workout,
                        onChanged: (v) => onToggleDone(sIdx, v ?? false),
                      ),
                    ),
                  ],
                ),
              );
            }),
            TextButton.icon(
              onPressed: onAddSet,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Thêm hiệp'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditSetDialog extends StatefulWidget {
  const _EditSetDialog({
    required this.exerciseName,
    required this.entry,
  });

  final String exerciseName;
  final ExerciseSetEntry entry;

  @override
  State<_EditSetDialog> createState() => _EditSetDialogState();
}

class _EditSetDialogState extends State<_EditSetDialog> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _repsCtrl;

  @override
  void initState() {
    super.initState();
    final cur = widget.entry;
    _weightCtrl = TextEditingController(
      text: cur.weightKg == cur.weightKg.roundToDouble()
          ? cur.weightKg.round().toString()
          : cur.weightKg.toStringAsFixed(1),
    );
    _repsCtrl = TextEditingController(text: cur.reps.toString());
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.entry;
    return AlertDialog(
      title: Text('${widget.exerciseName} — Hiệp ${cur.setNumber}'),
      content: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _weightCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Tạ (kg)'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _repsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Số lần (Reps)'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            final w =
                double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.')) ??
                    cur.weightKg;
            final r = int.tryParse(_repsCtrl.text.trim()) ?? cur.reps;
            Navigator.pop(
              context,
              cur.copyWith(
                weightKg: w.clamp(0.0, 500.0).toDouble(),
                reps: r.clamp(1, 200),
              ),
            );
          },
          child: const Text('Cập nhật'),
        ),
      ],
    );
  }
}

class _HudMetric extends StatelessWidget {
  const _HudMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 15,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
