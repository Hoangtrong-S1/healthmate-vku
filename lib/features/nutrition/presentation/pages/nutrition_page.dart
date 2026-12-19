import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/utils/date_utils.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/weekly_bar_chart.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_state.dart';
import 'package:healthmate_vku/features/nutrition/presentation/widgets/bmr_tdee_sheet.dart';
import 'package:healthmate_vku/features/nutrition/presentation/widgets/food_picker_sheet.dart';
import 'package:healthmate_vku/features/nutrition/presentation/widgets/meal_section_card.dart';
import 'package:healthmate_vku/features/nutrition/presentation/widgets/net_calorie_card.dart';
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
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile != null) {
      context.read<NutritionCubit>().loadTodayMeals(profile.id, profile: profile);
    }
  }

  String _dateLabel(DateTime selected) {
    final today = AppDateUtils.startOfDay(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    if (AppDateUtils.dayKey(selected) == AppDateUtils.dayKey(today)) {
      return 'Hôm nay · ${AppDateUtils.shortDayLabel(selected)}';
    }
    if (AppDateUtils.dayKey(selected) == AppDateUtils.dayKey(yesterday)) {
      return 'Hôm qua · ${AppDateUtils.shortDayLabel(selected)}';
    }
    return '${AppDateUtils.shortDayLabel(selected)}/${selected.year}';
  }

  bool _isToday(DateTime d) =>
      AppDateUtils.dayKey(d) == AppDateUtils.dayKey(DateTime.now());

  Future<void> _openBmrCalculator(
    BuildContext context,
    UserProfile profile,
    NutritionState state,
  ) async {
    final nutritionCubit = context.read<NutritionCubit>();
    final authCubit = context.read<AuthCubit>();

    final newPlan = await showBmrTdeeCalculatorSheet(
      context,
      profile: profile,
      currentPlan: state.caloriePlan,
    );
    if (newPlan == null || !mounted) return;

    await nutritionCubit.updateCaloriePlan(userId: profile.id, plan: newPlan);
    await authCubit.saveProfile(
      profile.copyWith(dailyCalorieGoal: newPlan.dailyCalorieTarget),
    );
  }

  Future<void> _openFoodPicker(
    BuildContext context, {
    required String userId,
    required MealType mealType,
    required List<NutritionFacts> recentFoods,
  }) async {
    final nutritionCubit = context.read<NutritionCubit>();
    final healthCubit = context.read<HealthCubit>();

    final picked = await showVietnameseFoodPickerSheet(
      context,
      initialMealType: mealType,
      recentFoods: recentFoods,
    );
    if (picked == null || !mounted) return;

    await nutritionCubit.addMeal(
      userId: userId,
      mealType: picked.mealType,
      facts: picked.facts,
    );
    await healthCubit.loadDashboard(userId);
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
        final canGoNext = !_isToday(state.selectedDate);

        return RefreshIndicator(
          onRefresh: () => context.read<NutritionCubit>().loadForDate(
                userId: profile.id,
                date: state.selectedDate,
                profile: profile,
              ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // Date selector bar (Yesterday / Today / Calendar)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context
                            .read<NutritionCubit>()
                            .shiftDate(profile.id, -1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () async {
                            final nutritionCubit =
                                context.read<NutritionCubit>();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: state.selectedDate,
                              firstDate: DateTime(2024),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null && mounted) {
                              await nutritionCubit.loadForDate(
                                userId: profile.id,
                                date: picked,
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 15,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _dateLabel(state.selectedDate),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: canGoNext
                            ? () => context
                                .read<NutritionCubit>()
                                .shiftDate(profile.id, 1)
                            : null,
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              NetCalorieCard(
                state: state,
                onOpenCalculator: () =>
                    _openBmrCalculator(context, profile, state),
                onToggleIncludeExercise: (val) => context
                    .read<NutritionCubit>()
                    .toggleIncludeExercise(userId: profile.id, include: val),
              ),
              const SizedBox(height: 12),
              if (state.isScanning)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 8),
                      Text('Đang quét và phân tích dữ liệu dinh dưỡng...'),
                    ],
                  ),
                )
              else ...[
                Card(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _pickSourceAndRun(
                      context,
                      (src) => context
                          .read<NutritionCubit>()
                          .analyzeFoodPhoto(source: src),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.primary,
                            child: Icon(
                              Icons.camera_enhance_rounded,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Chụp ảnh phân tích món ăn AI',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'Gemini Vision tự ước lượng Calo, Đạm, Carb & Chất béo',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.restaurant_menu_rounded,
                        label: 'Kho món Việt',
                        onTap: () => _openFoodPicker(
                          context,
                          userId: profile.id,
                          mealType: MealType.lunch,
                          recentFoods: state.recentFoods,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.document_scanner_rounded,
                        label: 'Quét nhãn',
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
                          onManualBarcode: () =>
                              _showDesktopBarcodeDialog(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.edit_note_rounded,
                        label: 'Thêm tay',
                        onTap: () =>
                            _showMealDialog(context, userId: profile.id),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              // 4 structured Meal Sections (Breakfast / Lunch / Dinner / Snack)
              ...MealType.values.map(
                (type) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MealSectionCard(
                    mealType: type,
                    budgetKcal: state.caloriePlan.mealBudget(type.code),
                    meals: state.mealsOfType(type),
                    onAddForMeal: () => _openFoodPicker(
                      context,
                      userId: profile.id,
                      mealType: type,
                      recentFoods: state.recentFoods,
                    ),
                    onDeleteMeal: (meal) async {
                      final healthCubit = context.read<HealthCubit>();
                      await context.read<NutritionCubit>().deleteMeal(
                            userId: profile.id,
                            mealId: meal.id,
                          );
                      await healthCubit.loadDashboard(profile.id);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
              WeeklyBarChart(
                title: 'Xu hướng Calo nạp 7 ngày',
                unit: 'kcal',
                points: state.calorieTrend,
                barColor: AppColors.calories,
                goalValue: state.caloriePlan.dailyCalorieTarget.toDouble(),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickSourceAndRun(
    BuildContext context,
    ValueChanged<ImageSource> action, {
    VoidCallback? onManualBarcode,
  }) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Chụp ảnh trực tiếp (Camera)'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            if (onManualBarcode != null)
              ListTile(
                leading: const Icon(Icons.keyboard_alt_outlined),
                title: const Text('Nhập số mã vạch thủ công'),
                onTap: () => Navigator.pop(ctx, 'manual'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'camera') {
      action(ImageSource.camera);
    } else if (choice == 'gallery') {
      action(ImageSource.gallery);
    } else if (choice == 'manual') {
      onManualBarcode?.call();
    }
  }

  Future<void> _showDesktopBarcodeDialog(BuildContext context) async {
    final codeCtrl = TextEditingController();
    final nutritionCubit = context.read<NutritionCubit>();
    const quickSamples = <MapEntry<String, String>>[
      MapEntry('TH true MILK', '8935217400058'),
      MapEntry('Vinamilk', '8934673101122'),
      MapEntry('Mì Hảo Hảo', '8934563138165'),
      MapEntry('Milo 180ml', '8934804026218'),
      MapEntry('Nutella', '3017620422003'),
    ];

    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tra cứu mã vạch sản phẩm'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: codeCtrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nhập hoặc dán mã EAN-13 / UPC',
                  hintText: 'Ví dụ: 8935217400058',
                  prefixIcon: Icon(Icons.qr_code_2_rounded),
                ),
                onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
              ),
              const SizedBox(height: 12),
              Text(
                'Thử nhanh mã phổ biến:',
                style: Theme.of(ctx).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: quickSamples
                    .map(
                      (s) => ActionChip(
                        label: Text(s.key),
                        onPressed: () => Navigator.pop(ctx, s.value),
                      ),
                    )
                    .toList(),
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
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 42),
            ),
            onPressed: () => Navigator.pop(ctx, codeCtrl.text.trim()),
            child: const Text('Tra cứu'),
          ),
        ],
      ),
    );
    codeCtrl.dispose();
    if (submitted != null && submitted.isNotEmpty && mounted) {
      await nutritionCubit.lookupBarcodeCode(submitted);
    }
  }

  Future<void> _showMealDialog(
    BuildContext context, {
    required String userId,
    NutritionFacts? initial,
    MealType initialType = MealType.lunch,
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
    MealType selectedType = initialType;
    final nutritionCubit = context.read<NutritionCubit>();
    final healthCubit = context.read<HealthCubit>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            initial == null
                ? 'Thêm món thủ công'
                : initial.source == 'barcode'
                    ? 'Xác nhận sản phẩm mã vạch'
                    : initial.source == 'ocr'
                        ? 'Xác nhận kết quả quét nhãn OCR'
                        : 'Xác nhận kết quả quét AI',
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
                    proteinG: double.tryParse(
                          proteinCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0,
                    carbsG: double.tryParse(
                          carbsCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0,
                    fatG: double.tryParse(
                          fatCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0,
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
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
