import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';

class PickedFoodResult {
  const PickedFoodResult({
    required this.mealType,
    required this.facts,
  });

  final MealType mealType;
  final NutritionFacts facts;
}

/// Searchable 63-item Vietnamese & Da Nang Food Catalog + Recent Quick Re-log + Portion Scaling.
Future<PickedFoodResult?> showVietnameseFoodPickerSheet(
  BuildContext context, {
  required MealType initialMealType,
  required List<NutritionFacts> recentFoods,
}) async {
  var mealType = initialMealType;
  var category = 'Tất cả';
  var query = '';
  FoodCatalogItem? selectedItem;
  double portionMultiplier = 1.0;

  return showModalBottomSheet<PickedFoodResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          final theme = Theme.of(ctx);
          final filtered = VietnameseFoodCatalog.search(
            query: query,
            category: category,
          );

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
                          'Kho món ăn Việt Nam',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      DropdownButton<MealType>(
                        value: mealType,
                        underline: const SizedBox.shrink(),
                        items: MealType.values
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.label),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => mealType = v);
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Tìm món ăn (vd: mì quảng, bún chả cá, cơm gà...)',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => query = v),
                  ),
                ),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: VietnameseFoodCatalog.categories.length,
                    separatorBuilder: (c, i) => const SizedBox(width: 8),
                    itemBuilder: (c, i) {
                      final cat = VietnameseFoodCatalog.categories[i];
                      return ChoiceChip(
                        label: Text(cat, style: const TextStyle(fontSize: 12)),
                        selected: category == cat,
                        onSelected: (_) => setState(() => category = cat),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                if (selectedItem != null)
                  _PortionScalerPanel(
                    item: selectedItem!,
                    multiplier: portionMultiplier,
                    mealType: mealType,
                    onMultiplierChanged: (m) =>
                        setState(() => portionMultiplier = m),
                    onCancel: () => setState(() {
                      selectedItem = null;
                      portionMultiplier = 1.0;
                    }),
                    onConfirm: () {
                      Navigator.pop(
                        ctx,
                        PickedFoodResult(
                          mealType: mealType,
                          facts: selectedItem!.toScaledFacts(portionMultiplier),
                        ),
                      );
                    },
                  )
                else
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        if (query.trim().isEmpty &&
                            category == 'Tất cả' &&
                            recentFoods.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                            child: Text(
                              'Thêm nhanh món gần đây',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: recentFoods
                                .take(6)
                                .map(
                                  (f) => ActionChip(
                                    avatar: const Icon(
                                      Icons.history_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      '${f.name} (${f.calories})',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    onPressed: () => Navigator.pop(
                                      ctx,
                                      PickedFoodResult(
                                        mealType: mealType,
                                        facts: f,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const Divider(height: 20),
                        ],
                        ...filtered.map(
                          (item) => ListTile(
                            title: Text(
                              item.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${item.servingLabel} (${item.servingGrams}g) · P:${item.proteinG.round()}g C:${item.carbsG.round()}g F:${item.fatG.round()}g',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Text(
                              '${item.calories} kcal',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.calories,
                              ),
                            ),
                            onTap: () => setState(() {
                              selectedItem = item;
                              portionMultiplier = 1.0;
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _PortionScalerPanel extends StatelessWidget {
  const _PortionScalerPanel({
    required this.item,
    required this.multiplier,
    required this.mealType,
    required this.onMultiplierChanged,
    required this.onCancel,
    required this.onConfirm,
  });

  final FoodCatalogItem item;
  final double multiplier;
  final MealType mealType;
  final ValueChanged<double> onMultiplierChanged;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final scaled = item.toScaledFacts(multiplier);
    final grams = (item.servingGrams * multiplier).round();

    return Expanded(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Khẩu phần chuẩn: ${item.servingLabel} (${item.servingGrams}g)',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onCancel,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Chọn khẩu phần: ${multiplier.toStringAsFixed(1)}× (~${grams}g)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [0.5, 1.0, 1.5, 2.0]
                      .map(
                        (m) => ChoiceChip(
                          label: Text('$m×'),
                          selected: (multiplier - m).abs() < 0.05,
                          onSelected: (_) => onMultiplierChanged(m),
                        ),
                      )
                      .toList(),
                ),
                Slider(
                  value: multiplier.clamp(0.25, 4.0),
                  min: 0.25,
                  max: 4.0,
                  divisions: 15,
                  label: '${multiplier.toStringAsFixed(2)}×',
                  onChanged: onMultiplierChanged,
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _ScaledStat(
                      label: 'Calo',
                      value: '${scaled.calories}',
                      color: AppColors.calories,
                    ),
                    _ScaledStat(
                      label: 'Đạm',
                      value: '${scaled.proteinG}g',
                      color: AppColors.primary,
                    ),
                    _ScaledStat(
                      label: 'Carb',
                      value: '${scaled.carbsG}g',
                      color: AppColors.secondary,
                    ),
                    _ScaledStat(
                      label: 'Béo',
                      value: '${scaled.fatG}g',
                      color: AppColors.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    'Thêm vào ${mealType.label} (+${scaled.calories} kcal)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScaledStat extends StatelessWidget {
  const _ScaledStat({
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
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
