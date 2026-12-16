import 'dart:async';

import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class GuidedRoutineCompletion {
  const GuidedRoutineCompletion({
    required this.durationSeconds,
    required this.exercises,
  });

  final int durationSeconds;
  final List<LoggedExerciseDetail> exercises;
}

class GuidedRoutinePlayerPage extends StatefulWidget {
  const GuidedRoutinePlayerPage({super.key, required this.routine});

  final GuidedRoutine routine;

  @override
  State<GuidedRoutinePlayerPage> createState() =>
      _GuidedRoutinePlayerPageState();
}

class _GuidedRoutinePlayerPageState extends State<GuidedRoutinePlayerPage> {
  int _exerciseIndex = 0;
  bool _isResting = false;
  bool _running = true;
  late int _remainingSeconds;
  int _totalElapsed = 0;
  Timer? _timer;
  final Set<int> _completedIndices = {};

  ExerciseItem get _currentExercise => widget.routine.exercises[_exerciseIndex];

  @override
  void initState() {
    super.initState();
    _remainingSeconds = _currentExercise.defaultDurationSeconds;
    _startTicker();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_running || !mounted) return;
      setState(() {
        _totalElapsed++;
        if (_remainingSeconds > 1) {
          _remainingSeconds--;
        } else {
          _advancePhase();
        }
      });
    });
  }

  void _advancePhase() {
    if (!_isResting) {
      _completedIndices.add(_exerciseIndex);
      if (_exerciseIndex >= widget.routine.exercises.length - 1) {
        _finishRoutine();
        return;
      }
      _isResting = true;
      _remainingSeconds = widget.routine.restBetweenSeconds;
    } else {
      _isResting = false;
      _exerciseIndex++;
      _remainingSeconds = _currentExercise.defaultDurationSeconds;
    }
  }

  void _nextStep() {
    setState(_advancePhase);
  }

  void _finishRoutine() {
    _timer?.cancel();
    _completedIndices.add(_exerciseIndex);
    final completed = _completedIndices
        .map((i) {
          final ex = widget.routine.exercises[i];
          return LoggedExerciseDetail(
            exerciseName: ex.name,
            muscleGroup: ex.muscleGroup,
            sets: [
              ExerciseSetEntry(
                setNumber: 1,
                reps: ex.defaultReps,
                weightKg: 0,
                completed: true,
              ),
            ],
          );
        })
        .toList();

    Navigator.pop(
      context,
      GuidedRoutineCompletion(
        durationSeconds: _totalElapsed.clamp(30, 7200),
        exercises: completed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalEx = widget.routine.exercises.length;
    final phaseColor = _isResting ? AppColors.water : AppColors.workout;
    final phaseTotal = _isResting
        ? widget.routine.restBetweenSeconds
        : _currentExercise.defaultDurationSeconds;
    final progress =
        phaseTotal > 0 ? (_remainingSeconds / phaseTotal).clamp(0.0, 1.0) : 0.0;
    final nextExercise = _exerciseIndex + 1 < totalEx
        ? widget.routine.exercises[_exerciseIndex + 1]
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.routine.title),
        actions: [
          TextButton(
            onPressed: _finishRoutine,
            child: const Text('Kết thúc'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: (_exerciseIndex + (_isResting ? 0.5 : 0)) / totalEx,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                color: phaseColor,
              ),
              const SizedBox(height: 8),
              Text(
                'Động tác ${_exerciseIndex + 1} / $totalEx · ${_currentExercise.muscleGroup}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Center(
                child: SizedBox(
                  width: 210,
                  height: 210,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 14,
                          color: phaseColor,
                          backgroundColor: phaseColor.withValues(alpha: 0.15),
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _isResting ? 'NGHỈ CHUYỂN BÀI' : 'THỰC HIỆN',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: phaseColor,
                              fontSize: 12,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_remainingSeconds}s',
                            style: theme.textTheme.displayLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _isResting
                    ? (nextExercise != null
                        ? 'Tiếp theo: ${nextExercise.name}'
                        : 'Chuẩn bị hoàn tất!')
                    : _currentExercise.name,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isResting
                    ? 'Hít thở sâu và chuẩn bị tư thế cho bài kế tiếp.'
                    : _currentExercise.description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => setState(() => _running = !_running),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(
                        _running
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(_running ? 'Tạm dừng' : 'Tiếp tục'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _nextStep,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        backgroundColor: phaseColor,
                      ),
                      icon: const Icon(Icons.skip_next_rounded),
                      label: Text(
                        _exerciseIndex >= totalEx - 1 && !_isResting
                            ? 'Hoàn tất'
                            : 'Tiếp theo',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
