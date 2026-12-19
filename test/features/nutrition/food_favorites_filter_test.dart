import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/presentation/widgets/food_picker_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadPreviewFonts() async {
  final segoeFonts = [
    r'C:\Windows\Fonts\segoeui.ttf',
    r'C:\Windows\Fonts\seguisb.ttf',
    r'C:\Windows\Fonts\segoeuib.ttf',
  ];
  final exeDir = File(Platform.resolvedExecutable).parent;
  final cacheDir = exeDir.parent.parent;
  final iconPaths = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '${cacheDir.path}${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts${Platform.pathSeparator}MaterialIcons-Regular.otf',
    r'D:\TTTT\.tooling\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  ];

  final fontFiles = <String, List<String>>{
    'Roboto': segoeFonts,
    'MaterialIcons': iconPaths,
  };
  for (final entry in fontFiles.entries) {
    final loader = FontLoader(entry.key);
    var loaded = false;
    for (final path in entry.value) {
      final f = File(path);
      if (f.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        loaded = true;
        if (entry.key == 'MaterialIcons') break;
      }
    }
    if (loaded) await loader.load();
  }
}

Future<void> _saveShot(
  WidgetTester tester,
  GlobalKey key,
  String outPath,
) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(outPath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(byteData!.buffer.asUint8List());
  });
}

void main() {
  test('VietnameseFoodCatalog filters High Protein, Low Calorie & Favorites accurately',
      () {
    final highProtein = VietnameseFoodCatalog.search(highProteinOnly: true);
    expect(highProtein, isNotEmpty);
    expect(highProtein.every((e) => e.proteinG >= 20.0), isTrue);

    final lowCalorie = VietnameseFoodCatalog.search(lowCalorieOnly: true);
    expect(lowCalorie, isNotEmpty);
    expect(lowCalorie.every((e) => e.calories <= 300), isTrue);

    // Combined eat-clean filter: High Protein (>= 20g) AND Low Calorie (<= 300 kcal)
    final eatClean = VietnameseFoodCatalog.search(
      highProteinOnly: true,
      lowCalorieOnly: true,
    );
    expect(eatClean.length, greaterThanOrEqualTo(6));
    expect(
      eatClean.every((e) => e.proteinG >= 20.0 && e.calories <= 300),
      isTrue,
    );
    expect(eatClean.any((e) => e.id == 'uc_ga_luoc'), isTrue);
    expect(eatClean.any((e) => e.id == 'whey_protein'), isTrue);

    // Favorites + diacritic-free search combination
    final favs = {'mi_quang_ech', 'uc_ga_luoc', 'trung_vit_lon'};
    final favOnly = VietnameseFoodCatalog.search(
      favoritesOnly: true,
      favoriteIds: favs,
    );
    expect(favOnly.length, 3);

    final favQuery = VietnameseFoodCatalog.search(
      query: 'mi quang',
      favoritesOnly: true,
      favoriteIds: favs,
    );
    expect(favQuery.map((e) => e.id), ['mi_quang_ech']);
  });

  test('FoodFavoritesStore persists and toggles favorites in SharedPreferences',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    expect(FoodFavoritesStore.load(prefs), isEmpty);

    var favs = await FoodFavoritesStore.toggle(prefs, const {}, 'mi_quang_ech');
    favs = await FoodFavoritesStore.toggle(prefs, favs, 'uc_ga_luoc');
    expect(favs, containsAll(['mi_quang_ech', 'uc_ga_luoc']));

    // Reload directly from SharedPreferences to verify persistence
    final reloaded = FoodFavoritesStore.load(prefs);
    expect(reloaded, {'mi_quang_ech', 'uc_ga_luoc'});

    // Toggle off removes entry
    final afterRemove =
        await FoodFavoritesStore.toggle(prefs, reloaded, 'mi_quang_ech');
    expect(afterRemove, {'uc_ga_luoc'});
    expect(FoodFavoritesStore.load(prefs), {'uc_ga_luoc'});
  });

  testWidgets(
      'FoodPickerSheet toggles Favorites (persisted), filters High Protein / Low Calorie & preserves search/scaling',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await tester.runAsync(SharedPreferences.getInstance);

    PickedFoodResult? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: FilledButton(
                onPressed: () async {
                  picked = await showVietnameseFoodPickerSheet(
                    ctx,
                    initialMealType: MealType.lunch,
                    recentFoods: const [],
                    prefs: prefs,
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();

    // Verify all 3 quick nutrition filter chips are present
    expect(find.text('Yêu thích'), findsOneWidget);
    expect(find.text('Giàu đạm (≥ 20g)'), findsOneWidget);
    expect(find.text('Ít Calo (≤ 300 kcal)'), findsOneWidget);

    // Favorite 'Mì Quảng ếch' via heart icon
    await tester.tap(find.byKey(const ValueKey('fav_mi_quang_ech')));
    await tester.pumpAndSettle();
    expect(find.text('Yêu thích (1)'), findsOneWidget);

    // Filter by High Protein + Low Calorie -> find 'Ức gà luộc / áp chảo' & favorite it
    await tester.tap(find.text('Giàu đạm (≥ 20g)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ít Calo (≤ 300 kcal)'));
    await tester.pumpAndSettle();

    expect(find.text('Ức gà luộc / áp chảo'), findsOneWidget);
    expect(find.text('Mì Quảng ếch'), findsNothing); // 520 kcal > 300

    await tester.tap(find.byKey(const ValueKey('fav_uc_ga_luoc')));
    await tester.pumpAndSettle();
    expect(find.text('Yêu thích (2)'), findsOneWidget);

    // Combine with Favorites chip -> only 'Ức gà luộc / áp chảo' matches all 3
    await tester.tap(find.text('Yêu thích (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Ức gà luộc / áp chảo'), findsOneWidget);
    expect(find.text('Tôm sú hấp / luộc'), findsNothing);

    // Turn off High Protein & Low Calorie -> both favorites show up
    await tester.tap(find.text('Giàu đạm (≥ 20g)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ít Calo (≤ 300 kcal)'));
    await tester.pumpAndSettle();
    expect(find.text('Mì Quảng ếch'), findsOneWidget);
    expect(find.text('Ức gà luộc / áp chảo'), findsOneWidget);

    // Verify diacritic-free search & portion scaling (0.5x, 1.0x, 1.5x, 2.0x) still work
    await tester.enterText(find.byType(TextField), 'uc ga');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ức gà luộc / áp chảo'));
    await tester.pumpAndSettle();

    expect(find.text('0.5×'), findsOneWidget);
    expect(find.text('1.0×'), findsOneWidget);
    expect(find.text('1.5×'), findsOneWidget);
    expect(find.text('2.0×'), findsOneWidget);

    await tester.tap(find.text('2.0×'));
    await tester.pumpAndSettle();
    expect(find.text('330'), findsOneWidget); // 165 * 2 = 330 kcal

    final addBtn = find.textContaining('Thêm vào Bữa trưa (+330 kcal)');
    await tester.ensureVisible(addBtn);
    await tester.pumpAndSettle();
    await tester.tap(addBtn);
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.facts.calories, 330);
    expect(picked!.facts.proteinG, 62.0);
    expect(
      FoodFavoritesStore.load(prefs),
      {'mi_quang_ech', 'uc_ga_luoc'},
    );
  });

  final shotDir = Platform.environment['HEALTHMATE_ISSUE11_SHOT_DIR'];
  if (shotDir != null && shotDir.isNotEmpty) {
    testWidgets('Capture Issue #11 Favorites & Nutrition Filter screenshots',
        (tester) async {
      await tester.runAsync(_loadPreviewFonts);
      tester.view.physicalSize = const Size(824, 1784);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({
        FoodFavoritesStore.storageKey: [
          'mi_quang_ech',
          'bun_cha_ca_da_nang',
          'uc_ga_luoc',
          'salad_uc_ga',
        ],
      });
      final prefs = await tester.runAsync(SharedPreferences.getInstance);

      final rootKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: rootKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme.copyWith(
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            home: Scaffold(
              appBar: AppBar(title: const Text('Dinh dưỡng & Calo Pro')),
              body: Builder(
                builder: (ctx) => Center(
                  child: FilledButton(
                    onPressed: () => showVietnameseFoodPickerSheet(
                      ctx,
                      initialMealType: MealType.lunch,
                      recentFoods: const [],
                      prefs: prefs,
                    ),
                    child: const Text('Mở Kho món Việt'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mở Kho món Việt'));
      await tester.pumpAndSettle();

      // 1. Favorites filter active
      await tester.tap(find.text('Yêu thích (4)'));
      await _saveShot(tester, rootKey, '$shotDir/issue11_1_favorites_filter.png');

      // 2. High Protein (>= 20g) + Low Calorie (<= 300 kcal) eat-clean combo
      await tester.tap(find.text('Yêu thích (4)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Giàu đạm (≥ 20g)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ít Calo (≤ 300 kcal)'));
      await _saveShot(
        tester,
        rootKey,
        '$shotDir/issue11_2_high_protein_low_cal.png',
      );

      // 3. Tap 'Ức gà luộc / áp chảo' -> Portion scaler with heart icon
      await tester.tap(find.text('Ức gà luộc / áp chảo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1.5×'));
      await _saveShot(
        tester,
        rootKey,
        '$shotDir/issue11_3_favorite_portion_scaler.png',
      );
    });
  }

  testWidgets('FoodPickerSheet supports searching "thịt lợn" and entering exact grams (200g)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    PickedFoodResult? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                picked = await showVietnameseFoodPickerSheet(
                  context,
                  initialMealType: MealType.lunch,
                  recentFoods: const [],
                  prefs: prefs,
                );
              },
              child: const Text('Open Picker'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();

    // Synonym search: "thit lon" finds "Thịt heo nạc luộc"
    await tester.enterText(find.byType(TextField).first, 'thit lon');
    await tester.pumpAndSettle();
    expect(find.text('Thịt heo nạc luộc'), findsOneWidget);

    await tester.tap(find.text('Thịt heo nạc luộc'));
    await tester.pumpAndSettle();

    // Enter exact 200g directly into portion_grams_input
    await tester.enterText(find.byKey(const Key('portion_grams_input')), '200');
    await tester.pumpAndSettle();

    // Base is 100g = 195 kcal -> 200g = 390 kcal
    final pork = VietnameseFoodCatalog.items.firstWhere((e) => e.id == 'thit_heo_luoc');
    final expectedKcal = (pork.calories * 2).round();
    final confirmBtn = find.text('Thêm vào Bữa trưa (+$expectedKcal kcal)');
    expect(confirmBtn, findsOneWidget);

    await tester.ensureVisible(confirmBtn);
    await tester.pumpAndSettle();
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.facts.calories, expectedKcal);
  });
}
