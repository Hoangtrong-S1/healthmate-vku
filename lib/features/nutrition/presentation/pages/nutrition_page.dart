import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';
import 'package:image_picker/image_picker.dart';

class NutritionPage extends StatefulWidget {
  const NutritionPage({super.key});

  @override
  State<NutritionPage> createState() => _NutritionPageState();
}

class _NutritionPageState extends State<NutritionPage> {
  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthCubit>().currentProfile?.id;
    if (userId != null) {
      context.read<NutritionCubit>().loadTodayMeals(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthCubit>().currentProfile;
    if (profile == null) return const SizedBox.shrink();

    return BlocConsumer<NutritionCubit, NutritionState>(
      listener: (context, state) {
        if (state.message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!)));
        }
        if (state.scannedDraft != null) {
          final draft = state.scannedDraft!;
          context.read<NutritionCubit>().clearDraft();
          _showMealDialog(context, userId: profile.id, initial: draft);
        }
      },
      builder: (context, state) {
        final goal = profile.dailyCalorieGoal;
        final progress =
            goal > 0 ? (state.totalCalories / goal).clamp(0.0, 1.0) : 0.0;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Năng lượng hôm nay',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${state.totalCalories} / $goal kcal',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppColors.calories,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(8),
                      color: AppColors.calories,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MacroPill(
                          label: 'Đạm',
                          value: '${state.totalProtein.toStringAsFixed(0)}g',
                          color: AppColors.primary,
                        ),
                        _MacroPill(
                          label: 'Tinh bột',
                          value: '${state.totalCarbs.toStringAsFixed(0)}g',
                          color: AppColors.secondary,
                        ),
                        _MacroPill(
                          label: 'Chất béo',
                          value: '${state.totalFat.toStringAsFixed(0)}g',
                          color: AppColors.accent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (state.isScanning)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.document_scanner_rounded,
                      label: 'Quét nhãn OCR',
                      onTap: () => _pickSourceAndRun(
                        context,
                        (src) => context
                            .read<NutritionCubit>()
                            .scanLabelOcr(source: src),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.qr_code_scanner_rounded,
                      label: 'Mã vạch',
                      onTap: () => _pickSourceAndRun(
                        context,
                        (src) => context
                            .read<NutritionCubit>()
                            .scanBarcode(source: src),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.add_circle_outline_rounded,
                      label: 'Thêm tay',
                      onTap: () =>
                          _showMealDialog(context, userId: profile.id),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 18),
            Text(
              'Nhật ký bữa ăn hôm nay (${state.meals.length})',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            if (state.meals.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Chưa có bữa ăn nào hôm nay. Quét nhãn dinh dưỡng bằng ML Kit hoặc thêm món thủ công!',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ...state.meals.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.calories.withValues(alpha: 0.14),
                        child: const Icon(
                          Icons.restaurant_rounded,
                          color: AppColors.calories,
                        ),
                      ),
                      title: Text(
                        m.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${m.mealType.label} · ${m.calories} kcal · P:${m.proteinG.round()}g C:${m.carbsG.round()}g F:${m.fatG.round()}g · ${AppDateUtils.timeLabel(m.loggedAt)}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final healthCubit = context.read<HealthCubit>();
                          await context.read<NutritionCubit>().deleteMeal(
                                userId: profile.id,
                                mealId: m.id,
                              );
                          await healthCubit.loadDashboard(profile.id);
                        },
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

  Future<void> _pickSourceAndRun(
    BuildContext context,
    ValueChanged<ImageSource> action,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Chụp ảnh trực tiếp (Camera)'),
              onTap: () {
                Navigator.pop(ctx);
                action(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () {
                Navigator.pop(ctx);
                action(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMealDialog(
    BuildContext context, {
    required String userId,
    NutritionFacts? initial,
  }) async {
    final nameCtrl = TextEditingController(text: initial?.name ?? '');
    final kcalCtrl =
        TextEditingController(text: initial?.calories.toString() ?? '');
    final proteinCtrl = TextEditingController(
      text: initial != null ? initial.proteinG.toStringAsFixed(1) : '0',
    );
    final carbsCtrl = TextEditingController(
      text: initial != null ? initial.carbsG.toStringAsFixed(1) : '0',
    );
    final fatCtrl = TextEditingController(
      text: initial != null ? initial.fatG.toStringAsFixed(1) : '0',
    );
    MealType selectedType = MealType.lunch;
    final nutritionCubit = context.read<NutritionCubit>();
    final healthCubit = context.read<HealthCubit>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            initial == null ? 'Thêm bữa ăn' : 'Xác nhận kết quả quét AI',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<MealType>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Bữa ăn'),
                  items: MealType.values
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Tên món ăn'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: kcalCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Calo (kcal)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: proteinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Đạm (g)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: carbsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Carb (g)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Béo (g)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final kcal = int.tryParse(kcalCtrl.text.trim()) ?? 0;
                if (name.isEmpty) return;
                Navigator.pop(ctx);
                await nutritionCubit.addMeal(
                  userId: userId,
                  mealType: selectedType,
                  facts: NutritionFacts(
                    name: name,
                    calories: kcal,
                    proteinG: double.tryParse(proteinCtrl.text.trim()) ?? 0,
                    carbsG: double.tryParse(carbsCtrl.text.trim()) ?? 0,
                    fatG: double.tryParse(fatCtrl.text.trim()) ?? 0,
                    source: initial?.source ?? 'manual',
                    barcode: initial?.barcode,
                  ),
                );
                await healthCubit.loadDashboard(userId);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      nameCtrl.dispose();
      kcalCtrl.dispose();
      proteinCtrl.dispose();
      carbsCtrl.dispose();
      fatCtrl.dispose();
    });
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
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
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
