import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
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
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/calorie_calculator.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/pages/nutrition_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class _OfflineConn implements ConnectivityService {
  @override
  Future<bool> get isOnline async => false;
  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

void main() {
  sqfliteFfiInit();

  test('CalorieCalculator computes Mifflin-St Jeor BMR, TDEE & Macro grams',
      () {
    // Male, 70kg, 175cm, 22yo => BMR = 700 + 1093.75 - 110 + 5 = 1689
    final malePlan = CalorieCalculator.calculatePlan(
      sex: BiologicalSex.male,
      weightKg: 70,
      heightCm: 175,
      age: 22,
      activityLevel: ActivityLevel.moderate, // x1.55 => 2618
      goalMode: WeightGoalMode.loseMild, // -300 => 2318
      macroPreset: MacroPreset.highProtein, // 35/40/25
    );
    expect(malePlan.bmr, 1689);
    expect(malePlan.tdee, 2618);
    expect(malePlan.dailyCalorieTarget, 2318);
    expect(malePlan.proteinTargetG, closeTo(203, 2));
    expect(malePlan.carbsTargetG, closeTo(232, 2));
    expect(malePlan.fatTargetG, closeTo(64, 2));

    // Net calories with 300 kcal exercise burned and 1200 kcal consumed
    expect(
      malePlan.remainingCalories(consumedCalories: 1200, burnedCalories: 300),
      2318 + 300 - 1200,
    );
    final noExercisePlan = malePlan.copyWith(includeExerciseCalories: false);
    expect(
      noExercisePlan.remainingCalories(
        consumedCalories: 1200,
        burnedCalories: 300,
      ),
      2318 - 1200,
    );
  });

  test('VietnameseFoodCatalog supports diacritic-free search & portion scaling',
      () {
    expect(VietnameseFoodCatalog.items.length, greaterThanOrEqualTo(60));

    // Verify all catalog IDs are unique and nutrition data is complete
    final ids = VietnameseFoodCatalog.items.map((e) => e.id).toSet();
    expect(ids.length, VietnameseFoodCatalog.items.length);
    for (final item in VietnameseFoodCatalog.items) {
      expect(item.calories, greaterThan(0));
      expect(item.servingGrams, greaterThan(0));
      expect(item.proteinG, greaterThanOrEqualTo(0));
      expect(item.carbsG, greaterThanOrEqualTo(0));
      expect(item.fatG, greaterThanOrEqualTo(0));
    }

    // Verify Da Nang & VKU student specialties
    final daNangItems =
        VietnameseFoodCatalog.search(category: 'Đặc sản Đà Nẵng');
    expect(daNangItems.length, greaterThanOrEqualTo(12));
    expect(
      VietnameseFoodCatalog.search(query: 'mi quang').length,
      greaterThanOrEqualTo(3),
    );
    expect(
      VietnameseFoodCatalog.search(query: 'banh trang cuon thit heo')
          .any((f) => f.id == 'banh_trang_cuon_thit_heo'),
      isTrue,
    );
    expect(
      VietnameseFoodCatalog.search(query: 'bun cha ca')
          .any((f) => f.id == 'bun_cha_ca_da_nang'),
      isTrue,
    );
    expect(
      VietnameseFoodCatalog.search(query: 'trung vit lon')
          .any((f) => f.id == 'trung_vit_lon'),
      isTrue,
    );
    expect(
      VietnameseFoodCatalog.search(query: 'sua dau nanh').length,
      greaterThanOrEqualTo(2),
    );
    expect(
      VietnameseFoodCatalog.search(query: 'com ga hoi an')
          .any((f) => f.id == 'com_ga_xe'),
      isTrue,
    );

    final matches = VietnameseFoodCatalog.search(query: 'pho bo');
    expect(matches.any((f) => f.id == 'pho_bo'), isTrue);

    final pho = matches.firstWhere((f) => f.id == 'pho_bo');
    final large = pho.toScaledFacts(1.5);
    expect(large.calories, (pho.calories * 1.5).round());
    expect(large.proteinG, closeTo(pho.proteinG * 1.5, 0.2));
    expect(large.name, contains('1.5×'));
  });

  test('NutritionRepository tracks 7-day trend, burned kcal & recent foods',
      () async {
    final db = await AppDatabase.inMemory(factory: databaseFactoryFfi);
    final healthRepo = HealthRepositoryImpl(
      localDataSource: HealthLocalDataSource(db),
      uuid: const Uuid(),
    );
    final nutritionRepo = NutritionRepositoryImpl(
      localDataSource: NutritionLocalDataSource(db),
      openFoodFacts: OpenFoodFactsDataSource(),
      uuid: const Uuid(),
    );

    const uid = 'u-cal-1';
    await healthRepo.addWorkoutLog(
      userId: uid,
      activityType: 'Chạy bộ',
      durationSeconds: 1800,
      caloriesBurned: 280,
    );
    await nutritionRepo.addMeal(
      userId: uid,
      mealType: MealType.breakfast,
      facts: VietnameseFoodCatalog.items.first.toScaledFacts(1.0),
    );

    final burnedRes = await nutritionRepo.getBurnedCaloriesForDate(
      userId: uid,
      date: DateTime.now(),
    );
    expect(burnedRes.getOrElse(() => 0), 280);

    final trendRes = await nutritionRepo.getCalorieTrend(userId: uid);
    final trend = trendRes.getOrElse(() => const []);
    expect(trend.length, 7);
    expect(trend.last.value, VietnameseFoodCatalog.items.first.calories);

    final recentRes = await nutritionRepo.getRecentFoods(uid);
    expect(recentRes.getOrElse(() => const []).length, 1);

    await db.close();
  });

  test('AiFoodPhotoService provides smart offline estimate from food filename',
      () async {
    final service = AiFoodPhotoService(connectivity: _OfflineConn());
    final res = await service.analyzeImagePath(
      '/tmp/pho_bo_lunch.jpg',
      fileName: 'pho_bo_lunch.jpg',
    );
    expect(res.facts.name, contains('Phở bò'));
    expect(res.facts.calories, 480);
    expect(res.facts.source, 'ai');
  });

  testWidgets('NutritionPage renders Net Calories, 4 meals & opens Food Picker',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late AppDatabase db;
    late AuthCubit authCubit;
    late HealthCubit healthCubit;
    late NutritionCubit nutritionCubit;

    await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      db = await AppDatabase.inMemory(factory: databaseFactoryFfi);

      final authRepo = AuthRepositoryImpl(
        localDataSource: AuthLocalDataSourceImpl(database: db, prefs: prefs),
        remoteDataSource: const AuthRemoteDataSourceImpl(null),
      );
      authCubit = AuthCubit(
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
      healthCubit = HealthCubit(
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
      nutritionCubit = NutritionCubit(
        repository: nutritionRepo,
        scanner: MlKitFoodScannerService(),
        prefs: prefs,
      );

      await authCubit.continueOfflineGuest();
      final p = authCubit.currentProfile!;
      await authCubit.saveProfile(p.copyWith(onboardingCompleted: true));
      await nutritionCubit.loadTodayMeals(p.id, profile: p);
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: nutritionCubit),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: NutritionPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cân bằng Calo (Net)'), findsOneWidget);
    expect(find.text('Kho món Việt'), findsOneWidget);

    await tester.tap(find.text('Kho món Việt'));
    await tester.pumpAndSettle();
    expect(find.text('Kho món ăn Việt Nam'), findsOneWidget);
    expect(find.text('Đặc sản Đà Nẵng'), findsOneWidget);
    await tester.tap(find.text('Đặc sản Đà Nẵng'));
    await tester.pumpAndSettle();
    expect(find.text('Mì Quảng ếch'), findsOneWidget);
    expect(find.text('Bún chả cá Đà Nẵng'), findsOneWidget);
    Navigator.of(tester.element(find.text('Kho món ăn Việt Nam'))).pop();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Bữa trưa'), 200);
    expect(find.text('Bữa sáng'), findsOneWidget);
    expect(find.text('Bữa trưa'), findsOneWidget);

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await nutritionCubit.close();
      await db.close();
    });
  });
}
