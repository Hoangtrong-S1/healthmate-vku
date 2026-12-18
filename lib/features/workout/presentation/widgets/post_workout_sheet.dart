import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

class PostWorkoutSummaryResult {
  const PostWorkoutSummaryResult({
    required this.rpe,
    required this.note,
  });

  final int rpe;
  final String note;
}

/// Interactive Post-Workout Summary Sheet capturing RPE (1..5) and personal note.
Future<PostWorkoutSummaryResult?> showPostWorkoutSummarySheet(
  BuildContext context, {
  required String activityType,
  required int durationSeconds,
  required int caloriesBurned,
  required String modeLabel,
  String? extraSummary,
  List<String> prBadges = const [],
}) {
  return showModalBottomSheet<PostWorkoutSummaryResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _PostWorkoutSummarySheetContent(
      activityType: activityType,
      durationSeconds: durationSeconds,
      caloriesBurned: caloriesBurned,
      modeLabel: modeLabel,
      extraSummary: extraSummary,
      prBadges: prBadges,
    ),
  );
}

class _PostWorkoutSummarySheetContent extends StatefulWidget {
  const _PostWorkoutSummarySheetContent({
    required this.activityType,
    required this.durationSeconds,
    required this.caloriesBurned,
    required this.modeLabel,
    this.extraSummary,
    this.prBadges = const [],
  });

  final String activityType;
  final int durationSeconds;
  final int caloriesBurned;
  final String modeLabel;
  final String? extraSummary;
  final List<String> prBadges;

  @override
  State<_PostWorkoutSummarySheetContent> createState() =>
      _PostWorkoutSummarySheetContentState();
}

class _PostWorkoutSummarySheetContentState
    extends State<_PostWorkoutSummarySheetContent> {
  static const _rpeLabels = [
    'Rất nhẹ',
    'Nhẹ',
    'Vừa sức',
    'Khá nặng',
    'Tối đa',
  ];

  int _selectedRpe = 3;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  String _formatDuration(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        6,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.workout.withValues(alpha: 0.14),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.workout,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hoàn tất buổi tập!',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${widget.activityType} · ${widget.modeLabel}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _StatPill(
                    label: 'Thời gian',
                    value: _formatDuration(widget.durationSeconds),
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatPill(
                    label: 'Calo đốt',
                    value: '${widget.caloriesBurned} kcal',
                    color: AppColors.calories,
                  ),
                ),
              ],
            ),
            if (widget.extraSummary != null &&
                widget.extraSummary!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  widget.extraSummary!,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
            if (widget.prBadges.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🏆 Kỷ lục cá nhân mới (PR)!',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.warning,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ...widget.prBadges.map(
                      (b) => Text(
                        '• $b',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              'Mức độ gắng sức (RPE): $_selectedRpe/5 — ${_rpeLabels[_selectedRpe - 1]}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (i) {
                final level = i + 1;
                final active = level == _selectedRpe;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 4 ? 6 : 0),
                    child: ChoiceChip(
                      label: Center(child: Text('$level')),
                      selected: active,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedRpe = level),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú sau buổi tập (tùy chọn)',
                hintText: 'Ví dụ: Hôm nay chạy khỏe, tăng thêm 2kg tạ...',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(
                  context,
                  PostWorkoutSummaryResult(
                    rpe: _selectedRpe,
                    note: _noteCtrl.text.trim(),
                  ),
                );
              },
              icon: const Icon(Icons.save_rounded),
              label: const Text('Lưu vào lịch sử'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Detail bottom sheet shown when tapping a past workout entry in History.
Future<void> showWorkoutDetailSheet(
  BuildContext context, {
  required WorkoutLog workout,
}) async {
  final meta = WorkoutSessionMeta.tryParse(workout.note);
  final mins = workout.durationSeconds ~/ 60;
  final secs = workout.durationSeconds % 60;
  final durationText =
      '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

  Color setTypeColor(SetType type) => switch (type) {
        SetType.warmup => AppColors.accent,
        SetType.dropset => AppColors.secondary,
        SetType.failure => AppColors.error,
        SetType.normal => AppColors.primary,
      };

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final hasVolumeOrPr = meta != null &&
          (meta.totalVolume > 0 || meta.prBadges.isNotEmpty);

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meta?.routineTitle ?? workout.activityType,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${workout.activityType} · ${meta?.modeLabel ?? "Tự do"} · ${AppDateUtils.shortDayLabel(workout.loggedAt)} ${AppDateUtils.timeLabel(workout.loggedAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatPill(
                        label: 'Thời lượng',
                        value: durationText,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: 'Calo đốt',
                        value: '${workout.caloriesBurned} kcal',
                        color: AppColors.calories,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: meta != null ? meta.rpeLabel : 'Cường độ',
                        value: meta != null ? 'RPE ${meta.rpe}/5' : 'Vừa',
                        color: AppColors.workout,
                      ),
                    ),
                  ],
                ),
                if (hasVolumeOrPr) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (meta.totalVolume > 0)
                        Chip(
                          avatar: const Icon(
                            Icons.fitness_center_rounded,
                            size: 15,
                          ),
                          label: Text(
                            'Tổng Volume: ${meta.totalVolume.round()} kg',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      if (meta.totalCompletedSets > 0)
                        Chip(
                          avatar: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 15,
                          ),
                          label: Text(
                            '${meta.totalCompletedSets} hiệp hoàn thành',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ...meta.prBadges.map(
                        (b) => Chip(
                          backgroundColor:
                              AppColors.accent.withValues(alpha: 0.16),
                          side: BorderSide(
                            color: AppColors.accent.withValues(alpha: 0.4),
                          ),
                          label: Text(
                            '🏆 $b',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (meta?.roundsCompleted != null) ...[
                  const SizedBox(height: 12),
                  Chip(
                    avatar: const Icon(Icons.repeat_rounded, size: 16),
                    label: Text('Hoàn thành ${meta!.roundsCompleted} vòng HIIT'),
                  ),
                ],
                if (meta != null && meta.exercises.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Chi tiết bài tập (${meta.exercises.length} bài)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...meta.exercises.map((ex) {
                    final doneSets =
                        ex.sets.where((s) => s.completed).toList();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant
                                .withValues(alpha: 0.6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    ex.exerciseName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (ex.totalVolume > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    'Vol ${ex.totalVolume.round()} kg',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.workout,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${ex.muscleGroup} · ${doneSets.length} hiệp${ex.best1RM > 0 ? " · 1RM ~${ex.best1RM.toStringAsFixed(1)} kg" : ""}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: doneSets.map((s) {
                                final typeColor = setTypeColor(s.setType);
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: typeColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: typeColor.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    'H${s.setNumber} (${s.setType.code}): ${s.compactLabel}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  Text(
                    'Loại set: N (Chính) · W (Khởi động) · D (Drop-set) · F (Tới ngưỡng)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (meta?.userNote != null && meta!.userNote!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Ghi chú cá nhân',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(meta.userNote!),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
