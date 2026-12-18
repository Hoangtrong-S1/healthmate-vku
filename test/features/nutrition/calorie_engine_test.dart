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
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class _OfflineConn implements ConnectivityService {
  @override
  Future<bool> get isOnline async => false;
  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

class _OnlineConn implements ConnectivityService {
  @override
  Future<bool> get isOnline async => true;
  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

class _StubAiFoodPhotoService extends AiFoodPhotoService {
  _StubAiFoodPhotoService(this.stubbedResult)
      : super(connectivity: _OnlineConn());

  final FoodPhotoAnalysisResult stubbedResult;

  @override
  Future<FoodPhotoAnalysisResult?> captureAndAnalyze({
    ImageSource source = ImageSource.camera,
    String? question,
  }) async =>
      stubbedResult;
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
    expect(res.elapsedMs, isNotNull);
  });

  test(
      'AiFoodPhotoService Online Cloud Vision analyzes 5 Vietnamese dishes with clamped macros & MIME detection',
      () async {
    final receivedMimes = <String>[];
    final mockCloudDishes = <String, Map<String, dynamic>>{
      'com_tam_suon.jpg': {
        'name': 'Cơm tấm sườn nướng',
        'portion': '1 đĩa (~420g)',
        'calories': 650,
        'protein_g': 31.24,
        'carbs_g': 78.18,
        'fat_g': 22.86,
        'confidence': 0.91,
        'notes': 'Giàu năng lượng, nên thêm rau xanh.',
      },
      'pho_bo_tai.png': {
        'name': 'Phở bò tái chín',
        'portion': '1 tô tiêu chuẩn (~500g)',
        'calories': 480,
        'protein_g': 28.0,
        'carbs_g': 58.0,
        'fat_g': 14.0,
        'confidence': 0.94,
        'notes': 'Cân bằng đạm và tinh bột tốt cho bữa sáng.',
      },
      'bun_cha_ca.webp': {
        'name': 'Bún chả cá Đà Nẵng',
        'portion': '1 tô (~500g)',
        'calories': 430,
        'protein_g': 26.0,
        'carbs_g': 56.0,
        'fat_g': 11.0,
        'confidence': 0.88,
        'notes': 'Ít béo, giàu đạm từ chả cá.',
      },
      'banh_mi_cha_bo.jpg': {
        'name': 'Bánh mì chả bò Đà Nẵng',
        'portion': '1 ổ (~185g)',
        'calories': 440,
        'protein_g': 20.0,
        'carbs_g': 52.0,
        'fat_g': 17.0,
        'confidence': 0.89,
        'notes': 'Tiện lợi cho bữa sáng sinh viên VKU.',
      },
      'trai_cay_chuoi.jpg': {
        'name': 'Chuối tiêu chín',
        'portion': '1 quả vừa (~110g)',
        'calories': 98,
        'protein_g': 1.2,
        'carbs_g': 25.0,
        'fat_g': 0.3,
        'confidence': 0.96,
        'notes': 'Nguồn kali và năng lượng nhanh trước tập.',
      },
    };

    for (final entry in mockCloudDishes.entries) {
      final service = AiFoodPhotoService(
        connectivity: _OnlineConn(),
        cloudAnalyzer: ({
          required String imageBase64,
          required String mimeType,
        }) async {
          receivedMimes.add(mimeType);
          return entry.value;
        },
      );
      final res = await service.analyzeImagePath(
        '/tmp/${entry.key}',
        fileName: entry.key,
      );
      expect(res.provider, 'gemini_vision');
      expect(res.facts.name, entry.value['name']);
      expect(res.facts.calories, entry.value['calories']);
      expect(res.facts.source, 'ai');
      expect(res.confidence, inInclusiveRange(0.8, 1.0));
      expect(res.elapsedMs, isNotNull);
    }

    expect(receivedMimes, [
      'image/jpeg',
      'image/png',
      'image/webp',
      'image/jpeg',
      'image/jpeg',
    ]);
  });

  test(
      'AiFoodPhotoService Offline fallback handles 5 VN dishes & avoids short-token false positives',
      () async {
    final service = AiFoodPhotoService(connectivity: _OfflineConn());

    final cases = <String, String>{
      'com_ga_hoi_an.jpg': 'Cơm gà xé Hội An',
      'Phở bò sáng.jpg': 'Phở bò tái chín',
      'bun_cha_ca.jpg': 'Bún chả cá Đà Nẵng',
      'banh_mi_sang.jpg': 'Bánh mì thịt chả pate',
      'trai_cay_chuoi.jpg': 'Chuối tiêu / chuối già',
    };

    for (final entry in cases.entries) {
      final res = await service.analyzeImagePath(
        '/tmp/${entry.key}',
        fileName: entry.key,
      );
      expect(res.provider, 'smart_offline');
      expect(res.facts.name, entry.value);
      expect(res.facts.calories, greaterThan(0));
    }

    // Ensure "bun_bo.jpg" matches Bún bò Huế (NOT Quả bơ via "bo")
    final bunBo = await service.analyzeImagePath(
      '/tmp/bun_bo.jpg',
      fileName: 'bun_bo.jpg',
    );
    expect(bunBo.facts.name, 'Bún bò Huế');

    // Ensure "xoi_gac.jpg" does NOT match Ổi tươi via "oi"
    final xoi = await service.analyzeImagePath(
      '/tmp/xoi_gac.jpg',
      fileName: 'xoi_gac.jpg',
    );
    expect(xoi.facts.name, isNot(contains('Ổi')));

    // Unknown camera filename gracefully returns generic editable estimate
    final unknown = await service.analyzeImagePath(
      '/tmp/IMG_20261217_120533.jpg',
      fileName: 'IMG_20261217_120533.jpg',
    );
    expect(unknown.provider, 'smart_offline');
    expect(unknown.facts.calories, 460);
  });

  test(
      'AiFoodPhotoService gracefully falls back to offline when Cloud Vision errors or times out',
      () async {
    final errorService = AiFoodPhotoService(
      connectivity: _OnlineConn(),
      cloudAnalyzer: ({
        required String imageBase64,
        required String mimeType,
      }) async {
        throw Exception('502 Bad Gateway');
      },
    );
    final res = await errorService.analyzeImagePath(
      '/tmp/mi_quang_ech.jpg',
      fileName: 'mi_quang_ech.jpg',
    );
    expect(res.provider, 'smart_offline');
    expect(res.facts.name, 'Mì Quảng ếch');
    expect(res.facts.calories, 520);

    final timeoutService = AiFoodPhotoService(
      connectivity: _OnlineConn(),
      cloudTimeout: const Duration(milliseconds: 30),
      cloudAnalyzer: ({
        required String imageBase64,
        required String mimeType,
      }) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return {'name': 'Late response', 'calories': 999};
      },
    );
    final timedOut = await timeoutService.analyzeImagePath(
      '/tmp/banh_mi_cha_bo_da_nang.jpg',
      fileName: 'banh_mi_cha_bo_da_nang.jpg',
    );
    expect(timedOut.provider, 'smart_offline');
    expect(timedOut.facts.name, 'Bánh mì chả bò Đà Nẵng');
  });

  test(
      'VietnameseFoodCatalog Da Nang & VKU dishes have realistic macro-to-calorie balance & multi-token diacritic-free search',
      () {
    const daNangIds = [
      'mi_quang_ech',
      'mi_quang_tom_thit',
      'banh_trang_cuon_thit_heo',
      'bun_cha_ca_da_nang',
      'bun_mam_nem',
      'cao_lau_hoi_an',
      'banh_xeo_nem_lui',
      'banh_beo_nam_loc',
      'com_ga_quay_da_nang',
      'banh_canh_ruong',
      'banh_dap_hen_xao',
      'ram_cuon_cai',
      'com_binh_dan_vku',
      'trung_vit_lon',
      'banh_mi_cha_bo_da_nang',
      'sua_dau_nanh_nong',
      'kem_bo_da_nang',
      'che_thai_sau_rieng',
    ];

    for (final id in daNangIds) {
      final item = VietnameseFoodCatalog.items.firstWhere((e) => e.id == id);
      final macroKcal = (item.proteinG * 4) + (item.carbsG * 4) + (item.fatG * 9);
      expect(
        (macroKcal - item.calories).abs(),
        lessThanOrEqualTo(45),
        reason: 'Macro kcal ($macroKcal) should align with calories (${item.calories}) for ${item.name}',
      );
    }

    // Multi-token diacritic-free searches
    expect(
      VietnameseFoodCatalog.search(query: 'banh xeo nem lui')
          .any((e) => e.id == 'banh_xeo_nem_lui'),
      isTrue,
    );
    expect(
      VietnameseFoodCatalog.search(query: 'com binh dan vku')
          .any((e) => e.id == 'com_binh_dan_vku'),
      isTrue,
    );
    expect(
      VietnameseFoodCatalog.search(query: 'kem bo da nang')
          .any((e) => e.id == 'kem_bo_da_nang'),
      isTrue,
    );
    expect(
      VietnameseFoodCatalog.search(query: 'banh mi cha bo')
          .any((e) => e.id == 'banh_mi_cha_bo_da_nang'),
      isTrue,
    );
  });

  testWidgets(
      'NutritionPage AI Vision photo flow allows editing estimated macros with comma decimal before saving',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late AppDatabase db;
    late AuthCubit authCubit;
    late HealthCubit healthCubit;
    late NutritionCubit nutritionCubit;

    final stubAnalyzer = _StubAiFoodPhotoService(
      const FoodPhotoAnalysisResult(
        facts: NutritionFacts(
          name: 'Bún chả cá Đà Nẵng',
          calories: 430,
          proteinG: 26.0,
          carbsG: 56.0,
          fatG: 11.0,
          source: 'ai',
        ),
        provider: 'gemini_vision',
        portionHint: '1 tô (~500g)',
        confidence: 0.92,
        note: 'Ít béo, giàu đạm từ chả cá.',
        elapsedMs: 1180,
      ),
    );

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
        photoAnalyzer: stubAnalyzer,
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

    // Tap AI Vision banner -> pick gallery -> confirm dialog appears
    await tester.tap(find.text('Chụp ảnh phân tích món ăn AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn ảnh từ thư viện'));
    await tester.pumpAndSettle();

    expect(find.text('Xác nhận kết quả quét AI'), findsOneWidget);
    expect(find.text('Bún chả cá Đà Nẵng'), findsOneWidget);
    expect(find.text('430'), findsOneWidget);

    // Edit calories & protein (using Vietnamese comma decimal) before saving
    await tester.enterText(
      find.widgetWithText(TextField, 'Calo (kcal)'),
      '465',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Đạm (g)'),
      '28,5',
    );
    await tester.tap(find.text('Lưu'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    expect(nutritionCubit.state.totalCalories, 465);
    expect(nutritionCubit.state.totalProtein, 28.5);
    expect(nutritionCubit.state.meals.length, 1);
    expect(nutritionCubit.state.meals.first.source, 'ai');

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await nutritionCubit.close();
      await db.close();
    });
  });

  testWidgets(
      'Food Picker diacritic-free search & 1.5x portion scaling logs meal accurately',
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

    await tester.tap(find.text('Kho món Việt'));
    await tester.pumpAndSettle();

    // Type diacritic-free query for a Da Nang specialty
    await tester.enterText(find.byType(TextField), 'banh trang cuon');
    await tester.pumpAndSettle();
    expect(find.text('Bánh tráng cuốn thịt heo hai đầu da'), findsOneWidget);

    // Tap item -> select 1.5x -> confirm
    await tester.tap(find.text('Bánh tráng cuốn thịt heo hai đầu da'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.5×'));
    await tester.pumpAndSettle();
    expect(find.text('840'), findsOneWidget);

    final confirmBtn = find.textContaining('Thêm vào Bữa trưa (+840 kcal)');
    await tester.ensureVisible(confirmBtn);
    await tester.pumpAndSettle();
    await tester.tap(confirmBtn);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    expect(nutritionCubit.state.totalCalories, 840);
    expect(nutritionCubit.state.meals.length, 1);

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await nutritionCubit.close();
      await db.close();
    });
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
