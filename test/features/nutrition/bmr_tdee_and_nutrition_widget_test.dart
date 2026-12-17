import 'dart:io';
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/repositories/nutrition_repository_impl.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/calorie_calculator.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/pages/nutrition_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class _TestNutritionHarness {
  _TestNutritionHarness({
    required this.db,
    required this.prefs,
    required this.authCubit,
    required this.healthCubit,
    required this.healthRepo,
    required this.nutritionRepo,
    required this.nutritionCubit,
  });

  final AppDatabase db;
  final SharedPreferences prefs;
  final AuthCubit authCubit;
  final HealthCubit healthCubit;
  final HealthRepositoryImpl healthRepo;
  final NutritionRepositoryImpl nutritionRepo;
  final NutritionCubit nutritionCubit;

  Future<void> dispose() async {
    await authCubit.close();
    await healthCubit.close();
    await nutritionCubit.close();
    await db.close();
  }
}

Future<_TestNutritionHarness> _createHarness({
  double weightKg = 65,
  double heightCm = 170,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.inMemory(factory: databaseFactoryFfi);

  final authRepo = AuthRepositoryImpl(
    localDataSource: AuthLocalDataSourceImpl(database: db, prefs: prefs),
    remoteDataSource: const AuthRemoteDataSourceImpl(null),
  );
  final authCubit = AuthCubit(
    getCurrentProfile: GetCurrentProfileUseCase(authRepo),
    signIn: SignInUseCase(authRepo),
    signUp: SignUpUseCase(authRepo),
    continueGuest: ContinueGuestUseCase(authRepo),
    updateProfile: UpdateProfileUseCase(authRepo),
    signOut: SignOutUseCase(authRepo),
  );
  final healthRepo = HealthRepositoryImpl(
    localDataSource: HealthLocalDataSource(db),
    uuid: const Uuid(),
  );
  final healthCubit = HealthCubit(
    repository: healthRepo,
    getDailySummary: GetDailyHealthSummaryUseCase(healthRepo),
    addWaterLog: AddWaterLogUseCase(healthRepo),
    addSleepLog: AddSleepLogUseCase(healthRepo),
    addWeightLog: AddWeightLogUseCase(healthRepo),
    addWorkoutLog: AddWorkoutLogUseCase(healthRepo),
  );
  final nutritionRepo = NutritionRepositoryImpl(
    localDataSource: NutritionLocalDataSource(db),
    openFoodFacts: OpenFoodFactsDataSource(),
    uuid: const Uuid(),
  );
  final nutritionCubit = NutritionCubit(
    repository: nutritionRepo,
    scanner: MlKitFoodScannerService(),
    prefs: prefs,
  );

  await authCubit.continueOfflineGuest(fullName: 'Sinh viên VKU');
  final p = authCubit.currentProfile!;
  await authCubit.saveProfile(
    p.copyWith(
      onboardingCompleted: true,
      weightKg: weightKg,
      heightCm: heightCm,
    ),
  );
  await nutritionCubit.loadTodayMeals(p.id, profile: authCubit.currentProfile);

  return _TestNutritionHarness(
    db: db,
    prefs: prefs,
    authCubit: authCubit,
    healthCubit: healthCubit,
    healthRepo: healthRepo,
    nutritionRepo: nutritionRepo,
    nutritionCubit: nutritionCubit,
  );
}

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
  sqfliteFfiInit();

  group('CalorieCalculator Mifflin-St Jeor full matrix', () {
    test('verifies BMR/TDEE/Macros across Male & Female × 5 ActivityLevels × 4 GoalModes',
        () {
      // Exact hand-verified Mifflin-St Jeor baselines:
      // Male 70kg, 175cm, 22yo => 700 + 1093.75 - 110 + 5 = 1688.75 => 1689
      final maleBmr = CalorieCalculator.calculateBmr(
        sex: BiologicalSex.male,
        weightKg: 70,
        heightCm: 175,
        age: 22,
      );
      expect(maleBmr, 1689);

      // Female 55kg, 162cm, 21yo => 550 + 1012.5 - 105 - 161 = 1296.5 => 1297
      final femaleBmr = CalorieCalculator.calculateBmr(
        sex: BiologicalSex.female,
        weightKg: 55,
        heightCm: 162,
        age: 21,
      );
      expect(femaleBmr, 1297);

      // Exact 166 kcal biological sex offset for identical anthropometrics
      final maleSame = CalorieCalculator.calculateBmr(
        sex: BiologicalSex.male,
        weightKg: 60,
        heightCm: 168,
        age: 20,
      );
      final femaleSame = CalorieCalculator.calculateBmr(
        sex: BiologicalSex.female,
        weightKg: 60,
        heightCm: 168,
        age: 20,
      );
      expect(maleSame - femaleSame, 166);

      // Test all 2 sexes × 5 activity levels × 4 weight goal modes = 40 plans
      for (final sex in BiologicalSex.values) {
        final w = sex == BiologicalSex.male ? 70.0 : 55.0;
        final h = sex == BiologicalSex.male ? 175.0 : 162.0;
        final age = sex == BiologicalSex.male ? 22 : 21;
        final expectedBmr = sex == BiologicalSex.male ? 1689 : 1297;
        final minSafe = sex == BiologicalSex.female ? 1200 : 1400;

        int prevTdee = 0;
        for (final activity in ActivityLevel.values) {
          final expectedTdee = (expectedBmr * activity.multiplier).round();
          expect(expectedTdee, greaterThan(prevTdee));
          prevTdee = expectedTdee;

          for (final goal in WeightGoalMode.values) {
            final plan = CalorieCalculator.calculatePlan(
              sex: sex,
              weightKg: w,
              heightCm: h,
              age: age,
              activityLevel: activity,
              goalMode: goal,
              macroPreset: MacroPreset.balanced,
            );
            final expectedTarget =
                (expectedTdee + goal.deltaKcal).clamp(minSafe, 5000);
            expect(plan.bmr, expectedBmr);
            expect(plan.tdee, expectedTdee);
            expect(plan.dailyCalorieTarget, expectedTarget);
            expect(plan.proteinTargetG, ((expectedTarget * 0.30) / 4).round());
            expect(plan.carbsTargetG, ((expectedTarget * 0.40) / 4).round());
            expect(plan.fatTargetG, ((expectedTarget * 0.30) / 9).round());

            // Meal budgets sum close to dailyCalorieTarget (25/35/30/10)
            final sumBudgets = plan.mealBudget('breakfast') +
                plan.mealBudget('lunch') +
                plan.mealBudget('dinner') +
                plan.mealBudget('snack');
            expect((sumBudgets - expectedTarget).abs(), lessThanOrEqualTo(2));
          }
        }
      }
    });

    test('enforces safe calorie floors (1200 Female / 1400 Male), MacroPresets & JSON round-trip',
        () {
      // Lightweight female sedentary loseFast => clamped safely to 1200 kcal
      final femaleSafe = CalorieCalculator.calculatePlan(
        sex: BiologicalSex.female,
        weightKg: 45,
        heightCm: 155,
        age: 22,
        activityLevel: ActivityLevel.sedentary,
        goalMode: WeightGoalMode.loseFast,
        macroPreset: MacroPreset.lowCarb,
        includeExerciseCalories: false,
      );
      expect(femaleSafe.dailyCalorieTarget, 1200);
      expect(femaleSafe.proteinTargetG, 90); // 1200 * 0.30 / 4
      expect(femaleSafe.carbsTargetG, 60); // 1200 * 0.20 / 4
      expect(femaleSafe.fatTargetG, 67); // 1200 * 0.50 / 9 = 66.67 => 67

      // Lightweight male sedentary loseFast => clamped safely to 1400 kcal
      final maleSafe = CalorieCalculator.calculatePlan(
        sex: BiologicalSex.male,
        weightKg: 52,
        heightCm: 160,
        age: 22,
        activityLevel: ActivityLevel.sedentary,
        goalMode: WeightGoalMode.loseFast,
        macroPreset: MacroPreset.highProtein,
      );
      expect(maleSafe.dailyCalorieTarget, 1400);

      // JSON round-trip preserves all fields including includeExerciseCalories
      final restored = CaloriePlan.fromJson(femaleSafe.toJson());
      expect(restored, femaleSafe);
    });

    test('persists includeExerciseCalories toggle in NutritionCubit & computes over-budget accurately',
        () async {
      final h = await _createHarness();
      final uid = h.authCubit.currentProfile!.id;

      expect(h.nutritionCubit.state.caloriePlan.includeExerciseCalories, isTrue);

      await h.nutritionCubit.toggleIncludeExercise(userId: uid, include: false);
      expect(
        h.nutritionCubit.state.caloriePlan.includeExerciseCalories,
        isFalse,
      );

      // Re-create cubit with same SharedPreferences and verify persisted toggle
      final reloadedCubit = NutritionCubit(
        repository: h.nutritionRepo,
        scanner: MlKitFoodScannerService(),
        prefs: h.prefs,
      );
      await reloadedCubit.loadTodayMeals(uid, profile: h.authCubit.currentProfile);
      expect(
        reloadedCubit.state.caloriePlan.includeExerciseCalories,
        isFalse,
      );

      // Verify over-budget negative remaining
      final plan = reloadedCubit.state.caloriePlan;
      final over = plan.remainingCalories(
        consumedCalories: plan.dailyCalorieTarget + 250,
        burnedCalories: 400,
      );
      expect(over, -250);

      await reloadedCubit.close();
      await h.dispose();
    });
  });

  group('BmrTdeeSheet & NutritionPage Widget Tests', () {
    testWidgets(
        'BmrTdeeSheet recalculates live when switching Sex, ActivityLevel, GoalMode & MacroPreset and applies plan',
        (tester) async {
      tester.view.physicalSize = const Size(824, 1784);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      late _TestNutritionHarness h;
      await tester.runAsync(() async {
        h = await _createHarness(weightKg: 60, heightCm: 165);
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: h.authCubit),
            BlocProvider.value(value: h.healthCubit),
            BlocProvider.value(value: h.nutritionCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: NutritionPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open BMR/TDEE calculator sheet
      await tester.tap(find.text('BMR/TDEE'));
      await tester.pumpAndSettle();
      expect(find.text('Tính BMR / TDEE & Macro'), findsOneWidget);

      // Switch to Female ('Nữ')
      await tester.tap(find.text('Nữ'));
      await tester.pumpAndSettle();

      // Select 'Vận động vừa (×1.55)'
      await tester.scrollUntilVisible(
        find.text('Vận động vừa (×1.55)'),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Vận động vừa (×1.55)'));
      await tester.pumpAndSettle();

      // Scroll down to GoalMode & MacroPreset & Apply button
      await tester.scrollUntilVisible(
        find.text('Tăng cơ (35/40/25)'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Giảm cân nhẹ (-300)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tăng cơ (35/40/25)'));
      await tester.pumpAndSettle();

      final expected = CalorieCalculator.calculatePlan(
        sex: BiologicalSex.female,
        weightKg: 60,
        heightCm: 165,
        age: 21,
        activityLevel: ActivityLevel.moderate,
        goalMode: WeightGoalMode.loseMild,
        macroPreset: MacroPreset.highProtein,
      );

      final applyBtn =
          find.text('Áp dụng mục tiêu ${expected.dailyCalorieTarget} kcal');
      await tester.scrollUntilVisible(
        applyBtn,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(applyBtn);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(h.nutritionCubit.state.caloriePlan.sex, BiologicalSex.female);
      expect(
        h.nutritionCubit.state.caloriePlan.activityLevel,
        ActivityLevel.moderate,
      );
      expect(
        h.nutritionCubit.state.caloriePlan.goalMode,
        WeightGoalMode.loseMild,
      );
      expect(
        h.nutritionCubit.state.caloriePlan.dailyCalorieTarget,
        expected.dailyCalorieTarget,
      );
      expect(
        h.authCubit.currentProfile!.dailyCalorieGoal,
        expected.dailyCalorieTarget,
      );

      await tester.runAsync(h.dispose);
    });

    testWidgets(
        'NetCalorieCard Switch toggles includeExerciseCalories live and updates effective budget',
        (tester) async {
      late _TestNutritionHarness h;
      await tester.runAsync(() async {
        h = await _createHarness();
        final uid = h.authCubit.currentProfile!.id;
        await h.healthRepo.addWorkoutLog(
          userId: uid,
          activityType: 'Chạy bộ',
          durationSeconds: 1800,
          caloriesBurned: 300,
        );
        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.lunch,
          facts: const NutritionFacts(
            name: 'Cơm ức gà áp chảo',
            calories: 500,
            proteinG: 42,
            carbsG: 52,
            fatG: 10,
          ),
        );
        await h.nutritionCubit.loadTodayMeals(
          uid,
          profile: h.authCubit.currentProfile,
        );
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: h.authCubit),
            BlocProvider.value(value: h.healthCubit),
            BlocProvider.value(value: h.nutritionCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: NutritionPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final baseGoal = h.nutritionCubit.state.caloriePlan.dailyCalorieTarget;
      expect(find.text('300 kcal'), findsOneWidget);
      expect(find.text('${baseGoal + 300} kcal'), findsOneWidget);

      // Toggle OFF exercise eat-back
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(h.nutritionCubit.state.caloriePlan.includeExerciseCalories, isFalse);
      expect(find.text('Tắt (300)'), findsOneWidget);
      expect(find.text('$baseGoal kcal'), findsWidgets);

      // Toggle back ON
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(h.nutritionCubit.state.caloriePlan.includeExerciseCalories, isTrue);
      expect(find.text('${baseGoal + 300} kcal'), findsOneWidget);

      await tester.runAsync(h.dispose);
    });

    testWidgets(
        'Date filter bar switches between Hôm nay and Hôm qua and loads corresponding meals',
        (tester) async {
      late _TestNutritionHarness h;
      await tester.runAsync(() async {
        h = await _createHarness();
        final uid = h.authCubit.currentProfile!.id;
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1, 12, 30);

        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.breakfast,
          facts: const NutritionFacts(
            name: 'Phở bò tái chín',
            calories: 480,
            proteinG: 28,
            carbsG: 58,
            fatG: 14,
          ),
          loggedAt: now,
        );
        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.lunch,
          facts: const NutritionFacts(
            name: 'Mì Quảng ếch',
            calories: 520,
            proteinG: 30,
            carbsG: 58,
            fatG: 18,
          ),
          loggedAt: yesterday,
        );
        await h.nutritionCubit.loadTodayMeals(
          uid,
          profile: h.authCubit.currentProfile,
        );
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: h.authCubit),
            BlocProvider.value(value: h.healthCubit),
            BlocProvider.value(value: h.nutritionCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: NutritionPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Today is active & next-day chevron is disabled
      expect(find.textContaining('Hôm nay'), findsOneWidget);
      expect(h.nutritionCubit.state.totalCalories, 480);
      final nextBtnToday = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
      );
      expect(nextBtnToday.onPressed, isNull);

      // Tap previous-day chevron -> switches to Hôm qua (520 kcal)
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Hôm qua'), findsOneWidget);
      expect(h.nutritionCubit.state.totalCalories, 520);
      expect(h.nutritionCubit.state.meals.first.name, 'Mì Quảng ếch');

      // Next-day chevron is now enabled; tap to return to Hôm nay
      final nextBtnYesterday = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
      );
      expect(nextBtnYesterday.onPressed, isNotNull);

      await tester.tap(find.byIcon(Icons.chevron_right_rounded));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Hôm nay'), findsOneWidget);
      expect(h.nutritionCubit.state.totalCalories, 480);

      await tester.runAsync(h.dispose);
    });

    testWidgets(
        'NetCalorieCard renders Macro Donut PieChart and Vượt kcal state when over daily budget',
        (tester) async {
      late _TestNutritionHarness h;
      await tester.runAsync(() async {
        h = await _createHarness();
        final uid = h.authCubit.currentProfile!.id;
        final overCalories =
            h.nutritionCubit.state.caloriePlan.dailyCalorieTarget + 320;
        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.dinner,
          facts: NutritionFacts(
            name: 'Tiệc nướng liên hoan VKU',
            calories: overCalories,
            proteinG: 120,
            carbsG: 260,
            fatG: 95,
          ),
        );
        await h.nutritionCubit.loadTodayMeals(
          uid,
          profile: h.authCubit.currentProfile,
        );
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: h.authCubit),
            BlocProvider.value(value: h.healthCubit),
            BlocProvider.value(value: h.nutritionCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: NutritionPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vượt kcal'), findsOneWidget);
      expect(find.text('320'), findsOneWidget);
      expect(find.byType(PieChart), findsOneWidget);

      await tester.runAsync(h.dispose);
    });
  });

  final shotDir = Platform.environment['HEALTHMATE_ISSUE12_SHOT_DIR'];
  if (shotDir != null && shotDir.isNotEmpty) {
    testWidgets('Capture Issue #12 BMR/TDEE, Exercise Toggle & Date Filter screenshots',
        (tester) async {
      await tester.runAsync(_loadPreviewFonts);
      tester.view.physicalSize = const Size(824, 1784);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      late _TestNutritionHarness h;
      await tester.runAsync(() async {
        h = await _createHarness(weightKg: 64, heightCm: 170);
        final uid = h.authCubit.currentProfile!.id;
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1, 12, 15);

        await h.healthRepo.addWorkoutLog(
          userId: uid,
          activityType: 'Chạy bộ công viên Biển Đông',
          durationSeconds: 1800,
          caloriesBurned: 300,
        );
        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.breakfast,
          facts: const NutritionFacts(
            name: 'Phở bò tái chín',
            calories: 480,
            proteinG: 28,
            carbsG: 58,
            fatG: 14,
          ),
          loggedAt: now,
        );
        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.lunch,
          facts: const NutritionFacts(
            name: 'Cơm ức gà áp chảo & rau',
            calories: 470,
            proteinG: 42,
            carbsG: 52,
            fatG: 9,
          ),
          loggedAt: now,
        );
        await h.nutritionRepo.addMeal(
          userId: uid,
          mealType: MealType.breakfast,
          facts: const NutritionFacts(
            name: 'Mì Quảng ếch',
            calories: 520,
            proteinG: 30,
            carbsG: 58,
            fatG: 18,
          ),
          loggedAt: yesterday,
        );
        await h.nutritionCubit.loadTodayMeals(
          uid,
          profile: h.authCubit.currentProfile,
        );
      });

      final rootKey = GlobalKey();
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: h.authCubit),
            BlocProvider.value(value: h.healthCubit),
            BlocProvider.value(value: h.nutritionCubit),
          ],
          child: RepaintBoundary(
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
                body: const NutritionPage(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open BMR/TDEE calculator sheet
      await tester.tap(find.text('BMR/TDEE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vận động vừa (×1.55)'));
      await _saveShot(tester, rootKey, '$shotDir/issue12_1_bmr_tdee_sheet.png');
      Navigator.of(tester.element(find.text('Tính BMR / TDEE & Macro'))).pop();
      await tester.pumpAndSettle();

      // 2. Toggle OFF includeExerciseCalories
      await tester.tap(find.byType(SwitchListTile));
      await _saveShot(
        tester,
        rootKey,
        '$shotDir/issue12_2_exercise_toggle_off.png',
      );

      // 3. Switch date filter to Hôm qua
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await _saveShot(
        tester,
        rootKey,
        '$shotDir/issue12_3_yesterday_date_filter.png',
      );

      await tester.runAsync(h.dispose);
    });
  }
}
