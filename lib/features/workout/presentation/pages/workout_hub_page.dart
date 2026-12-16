import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/weekly_bar_chart.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/guided_routine_player_page.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/guided_routines_list.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/hiit_interval_card.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/post_workout_sheet.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/sets_reps_workout_card.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/weekly_workout_header.dart';

enum _WorkoutMode { timer, hiit, setsReps, routines }

class WorkoutHubPage extends StatefulWidget {
  const WorkoutHubPage({super.key});

  @override
  State<WorkoutHubPage> createState() => _WorkoutHubPageState();
}

class _WorkoutHubPageState extends State<WorkoutHubPage> {
  static const _activities = ['Chạy bộ', 'Gym', 'Đạp xe', 'HIIT', 'Yoga'];
  static const _historyFilters = ['Tất cả', ..._activities];

  _WorkoutMode _mode = _WorkoutMode.timer;
  String _selectedActivity = 'Chạy bộ';
  String _historyFilter = 'Tất cả';

  // Free stopwatch state
  Timer? _stopwatchTimer;
  int _elapsedSeconds = 0;
  bool _running = false;

  @override
  void dispose() {
    _stopwatchTimer?.cancel();
    super.dispose();
  }

  void _toggleStopwatch() {
    if (_running) {
      _stopwatchTimer?.cancel();
      setState(() => _running = false);
    } else {
      setState(() => _running = true);
      _stopwatchTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _elapsedSeconds++);
      });
    }
  }

  String _formatDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '${h.toString().padLeft(2, '0')}:$mm:$ss' : '$mm:$ss';
  }

  Future<void> _saveWithSummary({
    required String activityType,
    required int durationSeconds,
    required String modeCode,
    required String modeLabel,
    String? routineTitle,
    int? roundsCompleted,
    List<LoggedExerciseDetail> exercises = const [],
  }) async {
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile == null || durationSeconds <= 0) return;

    final estCalories = WorkoutLog.estimateCalories(
      activityType: activityType,
      durationSeconds: durationSeconds,
      weightKg: profile.weightKg,
    );

    final extraParts = <String>[];
    if (routineTitle != null) extraParts.add('Gói tập: $routineTitle');
    if (roundsCompleted != null) extraParts.add('Hoàn thành $roundsCompleted vòng');
    if (exercises.isNotEmpty) {
      final setsDone =
          exercises.fold<int>(0, (sum, e) => sum + e.completedSets);
      extraParts.add('${exercises.length} bài tập · $setsDone hiệp đã xong');
    }

    final summary = await showPostWorkoutSummarySheet(
      context,
      activityType: activityType,
      durationSeconds: durationSeconds,
      caloriesBurned: estCalories,
      modeLabel: modeLabel,
      extraSummary: extraParts.isEmpty ? null : extraParts.join(' · '),
    );
    if (summary == null || !mounted) return;

    final meta = WorkoutSessionMeta(
      mode: modeCode,
      rpe: summary.rpe,
      routineTitle: routineTitle,
      userNote: summary.note,
      roundsCompleted: roundsCompleted,
      exercises: exercises,
    );

    await context.read<HealthCubit>().logWorkout(
          userId: profile.id,
          activityType: activityType,
          durationSeconds: durationSeconds,
          userWeightKg: profile.weightKg,
          note: meta.encode(),
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã lưu buổi tập ${routineTitle ?? activityType} (+$estCalories kcal)',
          ),
        ),
      );
    }
  }

  Future<void> _finishStopwatch() async {
    _stopwatchTimer?.cancel();
    final sec = _elapsedSeconds;
    setState(() {
      _running = false;
      _elapsedSeconds = 0;
    });
    await _saveWithSummary(
      activityType: _selectedActivity,
      durationSeconds: sec,
      modeCode: 'timer',
      modeLabel: 'Tự do',
    );
  }

  Future<void> _launchRoutine(GuidedRoutine routine) async {
    final completion = await Navigator.of(context).push<GuidedRoutineCompletion>(
      MaterialPageRoute(
        builder: (_) => GuidedRoutinePlayerPage(routine: routine),
      ),
    );
    if (completion == null || !mounted) return;

    await _saveWithSummary(
      activityType: routine.activityType,
      durationSeconds: completion.durationSeconds,
      modeCode: 'routine',
      modeLabel: 'Gói bài tập',
      routineTitle: routine.title,
      exercises: completion.exercises,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = context.watch<AuthCubit>().currentProfile;

    return BlocBuilder<HealthCubit, HealthState>(
      builder: (context, state) {
        final stats = WeeklyWorkoutStats.fromWorkouts(state.recentWorkouts);
        final filteredHistory = _historyFilter == 'Tất cả'
            ? state.recentWorkouts
            : state.recentWorkouts
                .where((w) => w.activityType == _historyFilter)
                .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            WeeklyWorkoutHeader(stats: stats),
            const SizedBox(height: 12),
            SegmentedButton<_WorkoutMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: _WorkoutMode.timer, label: Text('Tự do')),
                ButtonSegment(value: _WorkoutMode.hiit, label: Text('HIIT')),
                ButtonSegment(
                  value: _WorkoutMode.setsReps,
                  label: Text('Sets'),
                ),
                ButtonSegment(
                  value: _WorkoutMode.routines,
                  label: Text('Gói tập'),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (sel) => setState(() => _mode = sel.first),
            ),
            const SizedBox(height: 12),
            switch (_mode) {
              _WorkoutMode.timer => _buildStopwatchCard(
                  theme,
                  profile?.weightKg ?? 65,
                ),
              _WorkoutMode.hiit => HiitIntervalCard(
                  onFinishSession: ({
                    required int totalSeconds,
                    required int roundsCompleted,
                  }) =>
                      _saveWithSummary(
                    activityType: 'HIIT',
                    durationSeconds: totalSeconds,
                    modeCode: 'interval',
                    modeLabel: 'HIIT / Tabata',
                    roundsCompleted: roundsCompleted,
                  ),
                ),
              _WorkoutMode.setsReps => SetsRepsWorkoutCard(
                  onFinishSession: ({
                    required int durationSeconds,
                    required List<LoggedExerciseDetail> exercises,
                  }) =>
                      _saveWithSummary(
                    activityType: 'Gym',
                    durationSeconds: durationSeconds,
                    modeCode: 'sets',
                    modeLabel: 'Sets & Reps',
                    exercises: exercises,
                  ),
                ),
              _WorkoutMode.routines => GuidedRoutinesList(
                  onStartRoutine: _launchRoutine,
                ),
            },
            const SizedBox(height: 16),
            WeeklyBarChart(
              title: 'Phút tập luyện 7 ngày gần nhất',
              unit: 'phút',
              points: stats.dailyMinutesTrend,
              barColor: AppColors.workout,
              goalValue: 30,
            ),
            const SizedBox(height: 18),
            Text(
              'Lịch sử tập luyện (${filteredHistory.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _historyFilters.length,
                separatorBuilder: (c, i) => const SizedBox(width: 8),
                itemBuilder: (c, i) {
                  final f = _historyFilters[i];
                  return FilterChip(
                    label: Text(f, style: const TextStyle(fontSize: 12)),
                    selected: _historyFilter == f,
                    onSelected: (_) => setState(() => _historyFilter = f),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            if (filteredHistory.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Chưa có buổi tập nào khớp bộ lọc. Hãy chọn chế độ tập phía trên để bắt đầu!',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ...filteredHistory.map((w) {
                final meta = WorkoutSessionMeta.tryParse(w.note);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      onTap: () => showWorkoutDetailSheet(context, workout: w),
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.workout.withValues(alpha: 0.14),
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppColors.workout,
                        ),
                      ),
                      title: Text(
                        meta?.routineTitle ?? w.activityType,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${meta?.modeLabel ?? "Tự do"} · ${_formatDuration(w.durationSeconds)} · ${w.caloriesBurned} kcal'
                        '${meta != null ? " · RPE ${meta.rpe}/5" : ""}\n'
                        '${AppDateUtils.shortDayLabel(w.loggedAt)} ${AppDateUtils.timeLabel(w.loggedAt)} · Bấm xem chi tiết',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: profile == null
                            ? null
                            : () => context.read<HealthCubit>().deleteEntry(
                                  userId: profile.id,
                                  tableName: 'workout_logs',
                                  recordId: w.id,
                                ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _buildStopwatchCard(ThemeData theme, double userWeightKg) {
    final estCalories = WorkoutLog.estimateCalories(
      activityType: _selectedActivity,
      durationSeconds: _elapsedSeconds,
      weightKg: userWeightKg,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _activities.map((act) {
                return ChoiceChip(
                  label: Text(act),
                  selected: _selectedActivity == act,
                  onSelected: _running
                      ? null
                      : (_) => setState(() => _selectedActivity = act),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            Text(
              _formatDuration(_elapsedSeconds),
              style: theme.textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Ước tính tiêu hao: $estCalories kcal',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _toggleStopwatch,
                    icon: Icon(
                      _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(_running ? 'Tạm dừng' : 'Bắt đầu'),
                  ),
                ),
                if (_elapsedSeconds > 0) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _finishStopwatch,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Hoàn tất'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
