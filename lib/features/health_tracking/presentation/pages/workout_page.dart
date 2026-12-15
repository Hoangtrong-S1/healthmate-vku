import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';

class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

class _WorkoutPageState extends State<WorkoutPage> {
  static const _activities = ['Chạy bộ', 'Gym', 'Đạp xe', 'HIIT', 'Yoga'];

  String _selected = 'Chạy bộ';
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _running = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
    } else {
      setState(() => _running = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _elapsedSeconds++);
      });
    }
  }

  Future<void> _saveWorkout() async {
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile == null || _elapsedSeconds == 0) return;

    _timer?.cancel();
    final seconds = _elapsedSeconds;
    setState(() {
      _running = false;
      _elapsedSeconds = 0;
    });

    await context.read<HealthCubit>().logWorkout(
          userId: profile.id,
          activityType: _selected,
          durationSeconds: seconds,
          userWeightKg: profile.weightKg,
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu buổi tập $_selected!')),
      );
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = context.watch<AuthCubit>().currentProfile;
    final estCalories = WorkoutLog.estimateCalories(
      activityType: _selected,
      durationSeconds: _elapsedSeconds,
      weightKg: profile?.weightKg ?? 65,
    );

    return BlocBuilder<HealthCubit, HealthState>(
      builder: (context, state) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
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
                          selected: _selected == act,
                          onSelected: _running
                              ? null
                              : (_) => setState(() => _selected = act),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _formatDuration(_elapsedSeconds),
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ước tính tiêu hao: $estCalories kcal',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _toggleTimer,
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
                              onPressed: _saveWorkout,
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
            ),
            const SizedBox(height: 20),
            Text(
              'Lịch sử tập luyện gần đây',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (state.recentWorkouts.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Chưa có buổi tập nào. Bấm "Bắt đầu" để ghi nhận buổi tập đầu tiên!',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ...state.recentWorkouts.map(
                (w) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.workout.withValues(alpha: 0.14),
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppColors.workout,
                        ),
                      ),
                      title: Text(
                        w.activityType,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${_formatDuration(w.durationSeconds)} · ${w.caloriesBurned} kcal · ${AppDateUtils.shortDayLabel(w.loggedAt)} ${AppDateUtils.timeLabel(w.loggedAt)}',
                      ),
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
                ),
              ),
          ],
        );
      },
    );
  }
}
