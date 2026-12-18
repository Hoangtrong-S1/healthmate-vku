import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/di/service_locator.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/weekly_bar_chart.dart';
import 'package:healthmate_vku/features/workout/data/datasources/gym_template_storage.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/active_gym_session_page.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/guided_routine_player_page.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/guided_routines_list.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/gym_analytics_section.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/gym_sheets.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/hiit_interval_card.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/post_workout_sheet.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/weekly_workout_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _HubTab { gym, cardioHiit, analytics }

enum _CardioMode { stopwatch, hiit, guided }

class WorkoutHubPage extends StatefulWidget {
  const WorkoutHubPage({super.key});

  @override
  State<WorkoutHubPage> createState() => _WorkoutHubPageState();
}

class _WorkoutHubPageState extends State<WorkoutHubPage> {
  static const _activities = ['Chạy bộ', 'Đạp xe', 'Yoga', 'HIIT', 'Gym'];
  static const _historyFilters = WorkoutSessionMeta.historyFilterLabels;
  static const _splitFilters = [
    'Tất cả',
    'PPL',
    'Upper/Lower',
    'Full Body',
    'Tại nhà',
  ];

  _HubTab _tab = _HubTab.gym;
  _CardioMode _cardioMode = _CardioMode.stopwatch;
  String _selectedActivity = 'Chạy bộ';
  String _historyFilter = 'Tất cả';
  String _splitFilter = 'Tất cả';

  GymTemplateStorage? _templateStorage;
  List<GymTemplate> _customTemplates = const [];

  // Free stopwatch state
  Timer? _stopwatchTimer;
  int _elapsedSeconds = 0;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<SharedPreferences>()) {
      _templateStorage = GymTemplateStorage(sl<SharedPreferences>());
      _customTemplates = _templateStorage!.loadCustomTemplates();
    }
  }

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
      _stopwatchTimer?.cancel();
      setState(() => _running = true);
      _stopwatchTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsedSeconds++);
      });
    }
  }

  void _resetStopwatch() {
    _stopwatchTimer?.cancel();
    setState(() {
      _running = false;
      _elapsedSeconds = 0;
    });
  }

  String _formatDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '${h.toString().padLeft(2, '0')}:$mm:$ss' : '$mm:$ss';
  }

  Future<bool> _saveWithSummary({
    required String activityType,
    required int durationSeconds,
    required String modeCode,
    required String modeLabel,
    String? routineTitle,
    int? roundsCompleted,
    List<LoggedExerciseDetail> exercises = const [],
    List<String> prBadges = const [],
  }) async {
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile == null || durationSeconds <= 0) return false;

    final estCalories = WorkoutLog.estimateCalories(
      activityType: activityType,
      durationSeconds: durationSeconds,
      weightKg: profile.weightKg,
    );

    final extraParts = <String>[];
    if (routineTitle != null) extraParts.add(routineTitle);
    if (roundsCompleted != null) extraParts.add('$roundsCompleted vòng');
    if (exercises.isNotEmpty) {
      final setsDone =
          exercises.fold<int>(0, (sum, e) => sum + e.completedSets);
      final totalVol =
          exercises.fold<double>(0, (sum, e) => sum + e.totalVolume);
      extraParts.add('${exercises.length} bài · $setsDone hiệp');
      if (totalVol > 0) extraParts.add('Volume ${totalVol.round()} kg');
    }

    final summary = await showPostWorkoutSummarySheet(
      context,
      activityType: activityType,
      durationSeconds: durationSeconds,
      caloriesBurned: estCalories,
      modeLabel: modeLabel,
      extraSummary: extraParts.isEmpty ? null : extraParts.join(' · '),
      prBadges: prBadges,
    );
    if (summary == null || !mounted) return false;

    final meta = WorkoutSessionMeta(
      mode: modeCode,
      rpe: summary.rpe,
      routineTitle: routineTitle,
      userNote: summary.note,
      roundsCompleted: roundsCompleted,
      prBadges: prBadges,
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
            'Đã lưu ${routineTitle ?? activityType} (+$estCalories kcal${prBadges.isNotEmpty ? " · 🏆 ${prBadges.length} PR mới!" : ""})',
          ),
        ),
      );
    }
    return true;
  }

  Future<void> _startGymSession({
    required String title,
    required List<ExerciseItem> exercises,
    required List<WorkoutLog> history,
  }) async {
    final result = await Navigator.of(context).push<ActiveGymSessionResult>(
      MaterialPageRoute(
        builder: (_) => ActiveGymSessionPage(
          sessionTitle: title,
          initialExercises: exercises,
          history: history,
        ),
      ),
    );
    if (result == null || !mounted) return;

    await _saveWithSummary(
      activityType: 'Gym',
      durationSeconds: result.durationSeconds,
      modeCode: 'gym',
      modeLabel: 'Gym Pro',
      routineTitle: result.title,
      exercises: result.exercises,
      prBadges: result.newPrBadges,
    );
  }

  Future<void> _createCustomTemplate() async {
    final created = await showCreateGymTemplateSheet(context);
    if (created == null || !mounted) return;
    await _templateStorage?.saveTemplate(created);
    setState(() {
      _customTemplates = _templateStorage?.loadCustomTemplates() ??
          [created, ..._customTemplates];
    });
  }

  Future<void> _deleteCustomTemplate(String id) async {
    await _templateStorage?.deleteTemplate(id);
    setState(() {
      _customTemplates = _customTemplates.where((t) => t.id != id).toList();
    });
  }

  Future<void> _finishStopwatch() async {
    _stopwatchTimer?.cancel();
    final sec = _elapsedSeconds;
    setState(() => _running = false);
    final saved = await _saveWithSummary(
      activityType: _selectedActivity,
      durationSeconds: sec,
      modeCode: 'timer',
      modeLabel: 'Tự do',
    );
    if (saved && mounted) {
      setState(() => _elapsedSeconds = 0);
    }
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

        return Column(
          children: [
            // Clean 3-subtab navigation bar: Gym | Cardio & HIIT | Thống kê
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: SegmentedButton<_HubTab>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: _HubTab.gym,
                    icon: Icon(Icons.fitness_center_rounded, size: 17),
                    label: Text('Gym'),
                  ),
                  ButtonSegment(
                    value: _HubTab.cardioHiit,
                    icon: Icon(Icons.local_fire_department_rounded, size: 17),
                    label: Text('Cardio'),
                  ),
                  ButtonSegment(
                    value: _HubTab.analytics,
                    icon: Icon(Icons.insights_rounded, size: 17),
                    label: Text('Thống kê'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _HubTab.gym => _buildGymTab(theme, state.recentWorkouts, stats),
                _HubTab.cardioHiit =>
                  _buildCardioTab(theme, profile?.weightKg ?? 65),
                _HubTab.analytics => _buildAnalyticsTab(
                    theme,
                    profile?.id,
                    state.recentWorkouts,
                    stats,
                  ),
              },
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // SUBTAB 1: GYM PRO (Strong / Hevy experience)
  // ===========================================================================
  Widget _buildGymTab(
    ThemeData theme,
    List<WorkoutLog> history,
    WeeklyWorkoutStats stats,
  ) {
    final filteredSplits = _splitFilter == 'Tất cả'
        ? WorkoutCatalog.defaultGymTemplates
        : WorkoutCatalog.defaultGymTemplates
            .where((t) => t.splitTag == _splitFilter)
            .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        // Quick Start Gym Hero Card
        Card(
          color: AppColors.primary.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: AppColors.primary,
                      child: Icon(
                        Icons.fitness_center_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Buổi tập Gym mới',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Tuần này: ${stats.sessionsThisWeek} buổi · Volume ${stats.volumeThisWeekKg.round()} kg',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: () => _startGymSession(
                          title: 'Buổi Gym tự do',
                          exercises: [
                            WorkoutCatalog.byId('barbell_bench_press'),
                            WorkoutCatalog.byId('lat_pulldown'),
                            WorkoutCatalog.byId('barbell_squat'),
                          ],
                          history: history,
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Bắt đầu tập nhanh'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => showGymExerciseLibrarySheet(
                          context,
                          history: history,
                          pickMode: false,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.menu_book_rounded, size: 18),
                        label: Text('${WorkoutCatalog.exercises.length} bài'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Custom User Templates
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Mẫu buổi tập của tôi (${_customTemplates.length})',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _createCustomTemplate,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tạo mẫu riêng'),
            ),
          ],
        ),
        if (_customTemplates.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Bấm "+ Tạo mẫu riêng" để tự ghép giáo án Gym yêu thích của bạn và lưu lại dùng mỗi tuần.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          ..._customTemplates.map(
            (tpl) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GymTemplateCard(
                template: tpl,
                onStart: () => _startGymSession(
                  title: tpl.title,
                  exercises: tpl.exerciseIds.map(WorkoutCatalog.byId).toList(),
                  history: history,
                ),
                onDelete: () => _deleteCustomTemplate(tpl.id),
              ),
            ),
          ),

        const SizedBox(height: 16),
        Text(
          'Giáo án Gym chuẩn (Split Templates)',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _splitFilters.length,
            separatorBuilder: (c, i) => const SizedBox(width: 8),
            itemBuilder: (c, i) {
              final f = _splitFilters[i];
              return ChoiceChip(
                label: Text(f, style: const TextStyle(fontSize: 12)),
                selected: _splitFilter == f,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _splitFilter = f),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        ...filteredSplits.map(
          (tpl) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _GymTemplateCard(
              template: tpl,
              onStart: () => _startGymSession(
                title: tpl.title,
                exercises: tpl.exerciseIds.map(WorkoutCatalog.byId).toList(),
                history: history,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SUBTAB 2: CARDIO, HIIT & GUIDED HOME ROUTINES
  // ===========================================================================
  Widget _buildCardioTab(ThemeData theme, double userWeightKg) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Bấm giờ tự do'),
              selected: _cardioMode == _CardioMode.stopwatch,
              onSelected: (_) =>
                  setState(() => _cardioMode = _CardioMode.stopwatch),
            ),
            ChoiceChip(
              label: const Text('HIIT / Tabata'),
              selected: _cardioMode == _CardioMode.hiit,
              onSelected: (_) => setState(() => _cardioMode = _CardioMode.hiit),
            ),
            ChoiceChip(
              label: const Text('Gói tập tại nhà'),
              selected: _cardioMode == _CardioMode.guided,
              onSelected: (_) =>
                  setState(() => _cardioMode = _CardioMode.guided),
            ),
          ],
        ),
        const SizedBox(height: 12),
        switch (_cardioMode) {
          _CardioMode.stopwatch => _buildStopwatchCard(theme, userWeightKg),
          _CardioMode.hiit => HiitIntervalCard(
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
          _CardioMode.guided =>
            GuidedRoutinesList(onStartRoutine: _launchRoutine),
        },
      ],
    );
  }

  Future<void> _confirmAndDeleteWorkout(WorkoutLog workout, String userId) async {
    final meta = WorkoutSessionMeta.tryParse(workout.note);
    final label = meta?.routineTitle ?? workout.activityType;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa buổi tập?'),
        content: Text(
          'Bạn có chắc muốn xóa buổi tập "$label" khỏi lịch sử? Hành động này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<HealthCubit>().deleteEntry(
          userId: userId,
          tableName: 'workout_logs',
          recordId: workout.id,
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa buổi tập "$label" khỏi lịch sử')),
      );
    }
  }

  // ===========================================================================
  // SUBTAB 3: ANALYTICS, PR BOARD, MUSCLE BALANCE & HISTORY
  // ===========================================================================
  Widget _buildAnalyticsTab(
    ThemeData theme,
    String? userId,
    List<WorkoutLog> workouts,
    WeeklyWorkoutStats stats,
  ) {
    final filteredHistory = workouts
        .where((w) => WorkoutSessionMeta.matchesHistoryFilter(w, _historyFilter))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        WeeklyWorkoutHeader(stats: stats),
        const SizedBox(height: 12),
        GymAnalyticsSection(workouts: workouts),
        const SizedBox(height: 12),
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
                'Chưa có buổi tập nào khớp bộ lọc.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          ...filteredHistory.map((w) {
            final meta = WorkoutSessionMeta.tryParse(w.note);
            final volPart = (meta != null && meta.totalVolume > 0)
                ? ' · Vol ${meta.totalVolume.round()} kg'
                : '';
            final isHiit = w.activityType == 'HIIT' || meta?.mode == 'interval';
            final isGym = w.activityType == 'Gym' ||
                meta?.mode == 'gym' ||
                meta?.mode == 'sets';
            final iconData = isGym
                ? Icons.fitness_center_rounded
                : (isHiit
                    ? Icons.local_fire_department_rounded
                    : Icons.directions_run_rounded);
            final badgeColor = isGym
                ? AppColors.workout
                : (isHiit ? AppColors.calories : AppColors.primary);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  onTap: () => showWorkoutDetailSheet(context, workout: w),
                  leading: CircleAvatar(
                    backgroundColor: badgeColor.withValues(alpha: 0.14),
                    child: Icon(iconData, color: badgeColor),
                  ),
                  title: Text(
                    meta?.routineTitle ?? w.activityType,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${meta?.modeLabel ?? "Tự do"} · ${_formatDuration(w.durationSeconds)} · ${w.caloriesBurned} kcal$volPart\n'
                    '${AppDateUtils.shortDayLabel(w.loggedAt)} ${AppDateUtils.timeLabel(w.loggedAt)}${meta != null && meta.prBadges.isNotEmpty ? " · 🏆 ${meta.prBadges.length} PR" : ""}',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    tooltip: 'Xóa buổi tập',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: userId == null
                        ? null
                        : () => _confirmAndDeleteWorkout(w, userId),
                  ),
                ),
              ),
            );
          }),
      ],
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
                    label: Text(
                      _running
                          ? 'Tạm dừng'
                          : (_elapsedSeconds > 0 ? 'Tiếp tục' : 'Bắt đầu'),
                    ),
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
            if (_elapsedSeconds > 0 && !_running) ...[
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: _resetStopwatch,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Đặt lại đồng hồ'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GymTemplateCard extends StatelessWidget {
  const _GymTemplateCard({
    required this.template,
    required this.onStart,
    this.onDelete,
  });

  final GymTemplate template;
  final VoidCallback onStart;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = template.exerciseIds.map(WorkoutCatalog.byId).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.workout.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${template.splitTag} · ${items.length} bài',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.workout,
                    ),
                  ),
                ),
                const Spacer(),
                if (onDelete != null)
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, size: 19),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              template.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (template.subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                template.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: items
                  .take(4)
                  .map(
                    (e) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        e.name.split(' (').first,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onStart,
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 42),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('Bắt đầu buổi Gym này'),
            ),
          ],
        ),
      ),
    );
  }
}
