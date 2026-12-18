import 'package:flutter/material.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PickedFoodResult {
  const PickedFoodResult({
    required this.mealType,
    required this.facts,
  });

  final MealType mealType;
  final NutritionFacts facts;
}

/// Persists favorite Vietnamese food catalog IDs in [SharedPreferences].
class FoodFavoritesStore {
  const FoodFavoritesStore._();

  static const storageKey = 'healthmate_favorite_food_ids';

  static Set<String> load(SharedPreferences? prefs) {
    final list = prefs?.getStringList(storageKey);
    if (list == null) return <String>{};
    return list.toSet();
  }

  static Future<Set<String>> toggle(
    SharedPreferences? prefs,
    Set<String> current,
    String foodId,
  ) async {
    final next = Set<String>.from(current);
    if (!next.add(foodId)) {
      next.remove(foodId);
    }
    await prefs?.setStringList(storageKey, next.toList());
    return next;
  }
}

/// Searchable 63-item Vietnamese & Da Nang Food Catalog + Favorites +
/// Quick Nutrition Filters (High Protein / Low Calorie) + Recent Quick Re-log + Portion Scaling.
Future<PickedFoodResult?> showVietnameseFoodPickerSheet(
  BuildContext context, {
  required MealType initialMealType,
  required List<NutritionFacts> recentFoods,
  SharedPreferences? prefs,
}) async {
  SharedPreferences? resolvedPrefs = prefs;
  if (resolvedPrefs == null) {
    try {
      resolvedPrefs = await SharedPreferences.getInstance();
    } catch (_) {
      resolvedPrefs = null;
    }
  }
  if (!context.mounted) return null;

  return showModalBottomSheet<PickedFoodResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => FoodPickerSheet(
      initialMealType: initialMealType,
      recentFoods: recentFoods,
      prefs: resolvedPrefs,
    ),
  );
}

class FoodPickerSheet extends StatefulWidget {
  const FoodPickerSheet({
    super.key,
    required this.initialMealType,
    required this.recentFoods,
    this.prefs,
  });

  final MealType initialMealType;
  final List<NutritionFacts> recentFoods;
  final SharedPreferences? prefs;

  @override
  State<FoodPickerSheet> createState() => _FoodPickerSheetState();
}

class _FoodPickerSheetState extends State<FoodPickerSheet> {
  late MealType _mealType;
  String _category = 'Tất cả';
  String _query = '';
  bool _favoritesOnly = false;
  bool _highProteinOnly = false;
  bool _lowCalorieOnly = false;
  Set<String> _favoriteIds = <String>{};
  FoodCatalogItem? _selectedItem;
  double _portionMultiplier = 1.0;

  @override
  void initState() {
    super.initState();
    _mealType = widget.initialMealType;
    _favoriteIds = FoodFavoritesStore.load(widget.prefs);
  }

  Future<void> _toggleFavorite(String foodId) async {
    final updated = await FoodFavoritesStore.toggle(
      widget.prefs,
      _favoriteIds,
      foodId,
    );
    if (!mounted) return;
    setState(() => _favoriteIds = updated);
  }

  bool get _hasActiveQuickFilter =>
      _favoritesOnly || _highProteinOnly || _lowCalorieOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = VietnameseFoodCatalog.search(
      query: _query,
      category: _category,
      favoritesOnly: _favoritesOnly,
      highProteinOnly: _highProteinOnly,
      lowCalorieOnly: _lowCalorieOnly,
      favoriteIds: _favoriteIds,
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
                  value: _mealType,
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
                    if (v != null) setState(() => _mealType = v);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Tìm món ăn (vd: mì quảng, bún chả cá, cơm gà...)',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          // Quick smart nutrition filter chips: Yêu thích · Giàu đạm · Ít Calo
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                FilterChip(
                  showCheckmark: false,
                  avatar: Icon(
                    _favoritesOnly
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 16,
                    color: _favoritesOnly ? Colors.redAccent : null,
                  ),
                  label: Text(
                    _favoriteIds.isEmpty
                        ? 'Yêu thích'
                        : 'Yêu thích (${_favoriteIds.length})',
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: _favoritesOnly,
                  onSelected: (v) => setState(() => _favoritesOnly = v),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  showCheckmark: false,
                  avatar: Icon(
                    Icons.fitness_center_rounded,
                    size: 16,
                    color: _highProteinOnly ? AppColors.primary : null,
                  ),
                  label: const Text(
                    'Giàu đạm (≥ 20g)',
                    style: TextStyle(fontSize: 12),
                  ),
                  selected: _highProteinOnly,
                  onSelected: (v) => setState(() => _highProteinOnly = v),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  showCheckmark: false,
                  avatar: Icon(
                    Icons.local_fire_department_outlined,
                    size: 16,
                    color: _lowCalorieOnly ? AppColors.calories : null,
                  ),
                  label: const Text(
                    'Ít Calo (≤ 300 kcal)',
                    style: TextStyle(fontSize: 12),
                  ),
                  selected: _lowCalorieOnly,
                  onSelected: (v) => setState(() => _lowCalorieOnly = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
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
                  selected: _category == cat,
                  onSelected: (_) => setState(() => _category = cat),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          if (_selectedItem != null)
            _PortionScalerPanel(
              item: _selectedItem!,
              multiplier: _portionMultiplier,
              mealType: _mealType,
              isFavorite: _favoriteIds.contains(_selectedItem!.id),
              onToggleFavorite: () => _toggleFavorite(_selectedItem!.id),
              onMultiplierChanged: (m) =>
                  setState(() => _portionMultiplier = m),
              onCancel: () => setState(() {
                _selectedItem = null;
                _portionMultiplier = 1.0;
              }),
              onConfirm: () {
                Navigator.pop(
                  ctx,
                  PickedFoodResult(
                    mealType: _mealType,
                    facts: _selectedItem!.toScaledFacts(_portionMultiplier),
                  ),
                );
              },
            )
          else
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _favoritesOnly
                                  ? Icons.favorite_border_rounded
                                  : Icons.search_off_rounded,
                              size: 42,
                              color: theme.colorScheme.outline,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _favoritesOnly && _favoriteIds.isEmpty
                                  ? 'Chưa có món ăn yêu thích nào.\nNhấn biểu tượng tim để lưu món quen thuộc!'
                                  : 'Không tìm thấy món ăn phù hợp với bộ lọc hiện tại.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium,
                            ),
                            if (_hasActiveQuickFilter ||
                                _category != 'Tất cả') ...[
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: () => setState(() {
                                  _favoritesOnly = false;
                                  _highProteinOnly = false;
                                  _lowCalorieOnly = false;
                                  _category = 'Tất cả';
                                }),
                                child: const Text('Xóa bộ lọc'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        if (_query.trim().isEmpty &&
                            _category == 'Tất cả' &&
                            !_hasActiveQuickFilter &&
                            widget.recentFoods.isNotEmpty) ...[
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
                            children: widget.recentFoods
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
                                        mealType: _mealType,
                                        facts: f,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const Divider(height: 20),
                        ],
                        ...filtered.map((item) {
                          final isFav = _favoriteIds.contains(item.id);
                          return ListTile(
                            contentPadding:
                                const EdgeInsets.only(left: 12, right: 4),
                            title: Text(
                              item.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${item.servingLabel} (${item.servingGrams}g) · P:${item.proteinG.round()}g C:${item.carbsG.round()}g F:${item.fatG.round()}g',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${item.calories} kcal',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.calories,
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey('fav_${item.id}'),
                                  tooltip: isFav
                                      ? 'Bỏ yêu thích'
                                      : 'Thêm vào yêu thích',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    isFav
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: isFav
                                        ? Colors.redAccent
                                        : theme.colorScheme.outline,
                                    size: 20,
                                  ),
                                  onPressed: () => _toggleFavorite(item.id),
                                ),
                              ],
                            ),
                            onTap: () => setState(() {
                              _selectedItem = item;
                              _portionMultiplier = 1.0;
                            }),
                          );
                        }),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class _PortionScalerPanel extends StatelessWidget {
  const _PortionScalerPanel({
    required this.item,
    required this.multiplier,
    required this.mealType,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onMultiplierChanged,
    required this.onCancel,
    required this.onConfirm,
  });

  final FoodCatalogItem item;
  final double multiplier;
  final MealType mealType;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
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
                      tooltip:
                          isFavorite ? 'Bỏ yêu thích' : 'Thêm vào yêu thích',
                      onPressed: onToggleFavorite,
                      icon: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: isFavorite ? Colors.redAccent : null,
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
