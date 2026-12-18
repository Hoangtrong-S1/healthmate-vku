import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';

/// Filterable Gym Exercise Library sheet (Search + Muscle Group + Equipment).
Future<ExerciseItem?> showGymExerciseLibrarySheet(
  BuildContext context, {
  required List<WorkoutLog> history,
  bool pickMode = true,
}) async {
  var query = '';
  var muscle = 'Tất cả';
  var equipment = 'Tất cả';

  return showModalBottomSheet<ExerciseItem>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final theme = Theme.of(ctx);
        final lowerQuery = query.trim().toLowerCase();
        final filtered = WorkoutCatalog.exercises.where((ex) {
          if (muscle != 'Tất cả' && ex.muscleGroup != muscle) return false;
          if (equipment != 'Tất cả' && ex.equipment != equipment) return false;
          if (lowerQuery.isNotEmpty &&
              !ex.name.toLowerCase().contains(lowerQuery) &&
              !ex.muscleGroup.toLowerCase().contains(lowerQuery)) {
            return false;
          }
          return true;
        }).toList();

        return DraggableScrollableSheet(
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollCtrl) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        pickMode
                            ? 'Chọn bài tập (${filtered.length})'
                            : 'Thư viện ${WorkoutCatalog.exercises.length} bài Gym',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Tìm bài tập (vd: bench press, squat, xô...)',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => query = v),
                ),
              ),
              SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: WorkoutCatalog.muscleGroups.length,
                  separatorBuilder: (c, i) => const SizedBox(width: 6),
                  itemBuilder: (c, i) {
                    final m = WorkoutCatalog.muscleGroups[i];
                    return ChoiceChip(
                      label: Text(m, style: const TextStyle(fontSize: 12)),
                      selected: muscle == m,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => muscle = m),
                    );
                  },
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: WorkoutCatalog.equipmentFilters.length,
                  separatorBuilder: (c, i) => const SizedBox(width: 6),
                  itemBuilder: (c, i) {
                    final eq = WorkoutCatalog.equipmentFilters[i];
                    return FilterChip(
                      label: Text(eq, style: const TextStyle(fontSize: 11.5)),
                      selected: equipment == eq,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => equipment = eq),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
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
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${ex.muscleGroup} · ${ex.equipment}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Xem kỹ thuật',
                            icon: const Icon(Icons.info_outline_rounded, size: 20),
                            onPressed: () => showExerciseGuideSheet(
                              ctx,
                              exercise: ex,
                              history: history,
                            ),
                          ),
                          if (pickMode)
                            const Icon(
                              Icons.add_circle_rounded,
                              color: AppColors.primary,
                            ),
                        ],
                      ),
                      onTap: pickMode
                          ? () => Navigator.pop(ctx, ex)
                          : () => showExerciseGuideSheet(
                                ctx,
                                exercise: ex,
                                history: history,
                              ),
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
}

/// Shows 3-step technique guide, common mistake, equipment, and personal history.
Future<void> showExerciseGuideSheet(
  BuildContext context, {
  required ExerciseItem exercise,
  required List<WorkoutLog> history,
}) async {
  final progress =
      GymAnalyticsEngine.progressionForExercise(exercise.name, history);
  final bestWeight = progress.fold<double>(
    0,
    (b, p) => p.maxWeightKg > b ? p.maxWeightKg : b,
  );
  final best1RM = progress.fold<double>(
    0,
    (b, p) => p.estimated1RM > b ? p.estimated1RM : b,
  );

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text('Nhóm cơ: ${exercise.muscleGroup}'),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text('Dụng cụ: ${exercise.equipment}'),
                    ),
                    if (exercise.secondaryMuscles.isNotEmpty)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('Cơ phụ: ${exercise.secondaryMuscles}'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(exercise.description),
                if (exercise.steps.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Hướng dẫn kỹ thuật 3 bước',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  ...exercise.steps.asMap().entries.map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 11,
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.14),
                            child: Text(
                              '${e.key + 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(e.value)),
                        ],
                      ),
                    ),
                  ),
                ],
                if (exercise.commonMistake.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppColors.warning,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Lỗi hay gặp: ${exercise.commonMistake}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (progress.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'Thành tích của bạn ở bài này',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '🏆 Tạ nặng nhất: ${bestWeight.toStringAsFixed(1)} kg · 1RM ước tính: ${best1RM.toStringAsFixed(1)} kg (${progress.length} buổi đã tập)',
                    style: const TextStyle(
                      color: AppColors.workout,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...progress.reversed.take(4).map(
                    (pt) => Text(
                      '• ${AppDateUtils.shortDayLabel(pt.date)}: Max ${pt.maxWeightKg.toStringAsFixed(1)} kg · Volume ${pt.volumeKg.round()} kg',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Sheet to create a custom Gym Split Template saved in SharedPreferences.
Future<GymTemplate?> showCreateGymTemplateSheet(BuildContext context) {
  return showModalBottomSheet<GymTemplate>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _CreateGymTemplateSheetContent(),
  );
}

class _CreateGymTemplateSheetContent extends StatefulWidget {
  const _CreateGymTemplateSheetContent();

  @override
  State<_CreateGymTemplateSheetContent> createState() =>
      _CreateGymTemplateSheetContentState();
}

class _CreateGymTemplateSheetContentState
    extends State<_CreateGymTemplateSheetContent> {
  late final TextEditingController _titleCtrl;
  final List<String> _selectedIds = [];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      expand: false,
      builder: (ctx, scrollCtrl) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          4,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tạo mẫu buổi tập Gym riêng',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên buổi tập (vd: Ngày Ngực + Tay sau)',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Chọn bài tập (${_selectedIds.length} đã chọn)',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: WorkoutCatalog.exercises.length,
                itemBuilder: (c, i) {
                  final ex = WorkoutCatalog.exercises[i];
                  final checked = _selectedIds.contains(ex.id);
                  return CheckboxListTile(
                    dense: true,
                    value: checked,
                    title: Text(ex.name),
                    subtitle: Text('${ex.muscleGroup} · ${ex.equipment}'),
                    onChanged: (v) {
                      setState(() {
                        if (v ?? false) {
                          _selectedIds.add(ex.id);
                        } else {
                          _selectedIds.remove(ex.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _selectedIds.isEmpty
                  ? null
                  : () {
                      final title = _titleCtrl.text.trim().isEmpty
                          ? 'Buổi Gym tự tạo (${_selectedIds.length} bài)'
                          : _titleCtrl.text.trim();
                      Navigator.pop(
                        ctx,
                        GymTemplate(
                          id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                          title: title,
                          subtitle:
                              'Mẫu cá nhân · ${_selectedIds.length} bài tập',
                          splitTag: 'Tự tạo',
                          exerciseIds: List<String>.from(_selectedIds),
                          isCustom: true,
                        ),
                      );
                    },
              icon: const Icon(Icons.save_rounded),
              label: const Text('Lưu mẫu buổi tập'),
            ),
          ],
        ),
      ),
    );
  }
}
