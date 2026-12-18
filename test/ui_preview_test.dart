import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/core/sync/sync_status_card.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/domain/entities/coach_message.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/pages/ai_coach_page.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/auth/presentation/pages/login_page.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/app_shell_page.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/repositories/nutrition_repository_impl.dart';
import 'package:healthmate_vku/features/nutrition/domain/catalog/vietnamese_food_catalog.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
import 'package:healthmate_vku/features/nutrition/domain/services/nutrition_label_parser.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/pages/nutrition_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

class _PreviewAiPhotoService extends AiFoodPhotoService {
  _PreviewAiPhotoService(this._queue) : super(connectivity: _OfflineConn());

  final List<FoodPhotoAnalysisResult> _queue;
  int _idx = 0;

  @override
  Future<FoodPhotoAnalysisResult?> captureAndAnalyze({
    ImageSource source = ImageSource.camera,
    String? question,
  }) async {
    if (_idx >= _queue.length) return null;
    return _queue[_idx++];
  }
}

class _PreviewMlKitScanner extends MlKitFoodScannerService {
  @override
  Future<String?> scanBarcodeFromImage({
    ImageSource source = ImageSource.camera,
  }) async =>
      '8935217400058';

  @override
  Future<NutritionFacts?> scanNutritionLabel({
    ImageSource source = ImageSource.camera,
  }) async {
    const vinamilkOcr = '''
    Đảm bảo 100% sữa bò tươi nguyên chất
    Giá trị dinh dưỡng trung bình trong 100 ml
    Năng lượng / Energy (kcal/100ml): 73,2 kcal
    Chất đạm / Protein: 3,0 g
    Chất béo / Fat: 3,5 g
    Chất béo bão hòa / Saturated Fat: 2,1 g
    Hydrat cacbon / Carbohydrate: 7,4 g
    ''';
    return NutritionLabelParser.parse(
      vinamilkOcr,
      fallbackName: 'Sữa tươi Vinamilk 100% (OCR nhãn)',
    );
  }
}

List<String> _resolveMaterialIconFontPaths() {
  final paths = <String>[];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    paths.add(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  }
  // Resolve relative to flutter/bin/cache/dart-sdk/bin/dart.exe
  final exeDir = File(Platform.resolvedExecutable).parent;
  final cacheDir = exeDir.parent.parent;
  paths.add(
    '${cacheDir.path}${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts${Platform.pathSeparator}MaterialIcons-Regular.otf',
  );
  paths.add(
    r'D:\TTTT\.tooling\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );
  paths.add(
    r'C:\Users\hoang\develop\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );
  return paths;
}

Future<void> _loadRealFonts() async {
  final segoeFonts = [
    r'C:\Windows\Fonts\segoeui.ttf',
    r'C:\Windows\Fonts\seguisb.ttf',
    r'C:\Windows\Fonts\segoeuib.ttf',
  ];
  final fontFiles = <String, List<String>>{
    'Roboto': segoeFonts,
    'FlutterTest': segoeFonts,
    'MaterialIcons': _resolveMaterialIconFontPaths(),
  };

  for (final entry in fontFiles.entries) {
    final loader = FontLoader(entry.key);
    var loaded = false;
    for (final path in entry.value) {
      final f = File(path);
      if (f.existsSync()) {
        final bytes = f.readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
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
  final outDir = Platform.environment['HEALTHMATE_SHOT_DIR'];
  if (outDir == null || outDir.isEmpty) {
    test('UI preview capture skipped when HEALTHMATE_SHOT_DIR is unset', () {
      expect(true, isTrue);
    });
    return;
  }

  sqfliteFfiInit();

  testWidgets('Capture real HealthMate UI previews', (tester) async {
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(824, 1784);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    final db = await tester.runAsync(
      () => AppDatabase.inMemory(factory: databaseFactoryFfi),
    );

    final authRepo = AuthRepositoryImpl(
      localDataSource: AuthLocalDataSourceImpl(database: db!, prefs: prefs!),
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

    final healthLocal = HealthLocalDataSource(db);
    final healthRepo = HealthRepositoryImpl(
      localDataSource: healthLocal,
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
    );

    final coachCubit = AiCoachCubit(
      repository: AiCoachRepositoryImpl(
        connectivity: _OfflineConn(),
        uuid: const Uuid(),
      ),
      uuid: const Uuid(),
    );

    final syncCubit = SyncCubit(
      OfflineSyncEngine(
        database: db,
        connectivity: _OfflineConn(),
        transport: const SupabaseSyncTransport(null),
      ),
    );

    final themeCubit = ThemeCubit(prefs);
    final waterCupCubit = WaterCupCubit(prefs);

    // 1. Capture Login Page
    final loginKey = GlobalKey();
    await tester.pumpWidget(
      BlocProvider.value(
        value: authCubit,
        child: RepaintBoundary(
          key: loginKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            home: const LoginPage(),
          ),
        ),
      ),
    );
    await _saveShot(tester, loginKey, '$outDir/preview_login.png');

    // Seed realistic VKU student health data
    await tester.runAsync(() async {
      await authCubit.continueOfflineGuest(fullName: 'Hoàng Trọng');
      final p = authCubit.currentProfile!;
      await authCubit.saveProfile(p.copyWith(onboardingCompleted: true));
      final now = DateTime.now();

      // 7-day water history
      final dailyWater = [1800, 2100, 1650, 2300, 1950, 2200, 1500];
      for (var i = 0; i < dailyWater.length; i++) {
        final day = DateTime(now.year, now.month, now.day - (6 - i), 10, 0);
        await healthLocal.insertWaterLog(
          WaterLog(
            id: 'demo-w-$i',
            userId: p.id,
            amountMl: dailyWater[i],
            loggedAt: day,
          ),
        );
      }

      // Today sleep + weight + workouts + meals
      await healthRepo.addSleepLog(
        userId: p.id,
        durationHours: 7.5,
        quality: 4,
        bedtime: now.subtract(const Duration(hours: 8)),
        wakeTime: now,
      );
      await healthRepo.addWeightLog(userId: p.id, weightKg: 64.5);
      await healthRepo.addWorkoutLog(
        userId: p.id,
        activityType: 'Chạy bộ',
        durationSeconds: 1860,
        caloriesBurned: 285,
      );
      await nutritionRepo.addMeal(
        userId: p.id,
        mealType: MealType.breakfast,
        facts: const NutritionFacts(
          name: 'Phở bò tái chín',
          calories: 480,
          proteinG: 28,
          carbsG: 56,
          fatG: 14,
        ),
      );
      await nutritionRepo.addMeal(
        userId: p.id,
        mealType: MealType.lunch,
        facts: const NutritionFacts(
          name: 'Cơm ức gà áp chảo & rau xanh',
          calories: 620,
          proteinG: 44,
          carbsG: 64,
          fatG: 16,
          source: 'ocr',
        ),
      );

      await healthCubit.loadDashboard(p.id);
      await nutritionCubit.loadTodayMeals(p.id);
      await syncCubit.refreshPending();
      await coachCubit.sendMessage(
        prompt: 'Phân tích hôm nay',
        snapshot: HealthSnapshot(
          fullName: p.fullName,
          bmi: p.bmi,
          waterMl: 1500,
          waterGoalMl: p.dailyWaterGoalMl,
          sleepHours: 7.5,
          sleepGoalHours: p.dailySleepGoalHours,
          caloriesIntake: 1100,
          calorieGoal: p.dailyCalorieGoal,
          workoutMinutes: 31,
          caloriesBurned: 285,
        ),
      );
    });

    // 2. Capture AppShell (Dashboard Light, Nutrition, Workout, AI Coach, Dashboard Dark)
    final shellKey = GlobalKey();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: themeCubit),
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: waterCupCubit),
          BlocProvider.value(value: nutritionCubit),
          BlocProvider.value(value: coachCubit),
          BlocProvider.value(value: syncCubit),
        ],
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, mode) => RepaintBoundary(
            key: shellKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const AppShellPage(
                nutritionTab: NutritionPage(),
                aiCoachTab: AiCoachPage(),
                syncSection: SyncStatusCard(),
              ),
            ),
          ),
        ),
      ),
    );
    await _saveShot(tester, shellKey, '$outDir/preview_dashboard_light.png');

    await tester.tap(find.text('Ăn uống'));
    await _saveShot(tester, shellKey, '$outDir/preview_nutrition.png');

    await tester.tap(find.text('Tập luyện'));
    await _saveShot(tester, shellKey, '$outDir/preview_workout.png');

    await tester.tap(find.text('AI Coach'));
    await _saveShot(tester, shellKey, '$outDir/preview_ai_coach.png');

    await tester.tap(find.text('Hôm nay'));
    await tester.runAsync(() => themeCubit.setThemeMode(ThemeMode.dark));
    await _saveShot(tester, shellKey, '$outDir/preview_dashboard_dark.png');

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await nutritionCubit.close();
      await coachCubit.close();
      await syncCubit.close();
      await themeCubit.close();
      await db.close();
    });
  });

  testWidgets('Capture Issue #3 Da Nang catalog & ML Kit OCR/Barcode previews',
      (tester) async {
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(824, 1784);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    final db = await tester.runAsync(
      () => AppDatabase.inMemory(factory: databaseFactoryFfi),
    );

    final authRepo = AuthRepositoryImpl(
      localDataSource: AuthLocalDataSourceImpl(database: db!, prefs: prefs!),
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
    final mockOff = OpenFoodFactsDataSource(
      client: MockClient((req) async {
        final payload = {
          'status': 1,
          'product': {
            'product_name': 'TH -TRUE MILK pure 180ML x 4',
            'product_name_vi': 'Sữa TH true milk không đường 180ml',
            'brands': 'TH True Milk',
            'nutriments': {
              'energy-kcal_100g': 60.1,
              'proteins_100g': 3.0,
              'carbohydrates_100g': 4.6,
              'fat_100g': 3.3,
            },
          },
        };
        return http.Response.bytes(
          utf8.encode(jsonEncode(payload)),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final nutritionRepo = NutritionRepositoryImpl(
      localDataSource: NutritionLocalDataSource(db),
      openFoodFacts: mockOff,
      uuid: const Uuid(),
    );
    final nutritionCubit = NutritionCubit(
      repository: nutritionRepo,
      scanner: _PreviewMlKitScanner(),
      prefs: prefs,
    );

    await tester.runAsync(() async {
      await authCubit.continueOfflineGuest(fullName: 'Sinh viên VKU');
      final p = authCubit.currentProfile!;
      await authCubit.saveProfile(p.copyWith(onboardingCompleted: true));

      // Seed Da Nang specialty meals + barcode item
      final miQuangEch = VietnameseFoodCatalog.items
          .firstWhere((e) => e.id == 'mi_quang_ech');
      final banhTrang = VietnameseFoodCatalog.items
          .firstWhere((e) => e.id == 'banh_trang_cuon_thit_heo');
      final trungVitLon = VietnameseFoodCatalog.items
          .firstWhere((e) => e.id == 'trung_vit_lon');

      await nutritionRepo.addMeal(
        userId: p.id,
        mealType: MealType.breakfast,
        facts: miQuangEch.toScaledFacts(1.0),
      );
      await nutritionRepo.addMeal(
        userId: p.id,
        mealType: MealType.lunch,
        facts: banhTrang.toScaledFacts(1.0),
      );
      await nutritionRepo.addMeal(
        userId: p.id,
        mealType: MealType.snack,
        facts: trungVitLon.toScaledFacts(1.0),
      );
      await healthRepo.addWorkoutLog(
        userId: p.id,
        activityType: 'Chạy bộ công viên Biển Đông',
        durationSeconds: 1800,
        caloriesBurned: 260,
      );
      await nutritionCubit.loadTodayMeals(p.id, profile: p);
    });

    final rootKey = GlobalKey();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: nutritionCubit),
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
              appBar: AppBar(
                title: const Text('Dinh dưỡng & Calo Pro'),
              ),
              body: const NutritionPage(),
            ),
          ),
        ),
      ),
    );
    await _saveShot(tester, rootKey, '$outDir/issue3_1_nutrition_danang.png');

    // 2. Open Food Picker & select 'Đặc sản Đà Nẵng'
    await tester.tap(find.text('Kho món Việt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đặc sản Đà Nẵng'));
    await _saveShot(tester, rootKey, '$outDir/issue3_2_catalog_danang.png');

    // 3. Tap 'Bún chả cá Đà Nẵng' & scale to 1.5x
    await tester.tap(find.text('Bún chả cá Đà Nẵng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.5×'));
    await _saveShot(tester, rootKey, '$outDir/issue3_3_portion_scaler.png');

    // Close picker sheet
    Navigator.of(tester.element(find.text('Kho món ăn Việt Nam'))).pop();
    await tester.pumpAndSettle();

    // 4. Trigger Barcode scan flow -> confirm dialog
    await tester.runAsync(() => nutritionCubit.scanBarcode());
    await _saveShot(tester, rootKey, '$outDir/issue3_4_barcode_confirm.png');
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();

    // 5. Trigger OCR scan flow -> confirm dialog
    await tester.runAsync(() => nutritionCubit.scanLabelOcr());
    await _saveShot(tester, rootKey, '$outDir/issue3_5_ocr_confirm.png');
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await nutritionCubit.close();
      await db.close();
    });
  });

  testWidgets('Capture Issue #6 AI Vision Online & Offline QA previews',
      (tester) async {
    await tester.runAsync(_loadRealFonts);
    tester.view.physicalSize = const Size(824, 1784);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    final db = await tester.runAsync(
      () => AppDatabase.inMemory(factory: databaseFactoryFfi),
    );

    final authRepo = AuthRepositoryImpl(
      localDataSource: AuthLocalDataSourceImpl(database: db!, prefs: prefs!),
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

    final previewPhotoAnalyzer = _PreviewAiPhotoService(const [
      FoodPhotoAnalysisResult(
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
      FoodPhotoAnalysisResult(
        facts: NutritionFacts(
          name: 'Cơm gà xé Hội An',
          calories: 580,
          proteinG: 30.0,
          carbsG: 72.0,
          fatG: 18.0,
          source: 'ai',
        ),
        provider: 'smart_offline',
        portionHint: '1 đĩa (400g)',
        confidence: 0.75,
        note: 'Ước tính ngoại tuyến — chỉnh nhanh tên món/calo nếu cần.',
        elapsedMs: 6,
      ),
    ]);

    final nutritionCubit = NutritionCubit(
      repository: nutritionRepo,
      scanner: _PreviewMlKitScanner(),
      photoAnalyzer: previewPhotoAnalyzer,
      prefs: prefs,
    );

    await tester.runAsync(() async {
      await authCubit.continueOfflineGuest(fullName: 'Sinh viên VKU');
      final p = authCubit.currentProfile!;
      await authCubit.saveProfile(p.copyWith(onboardingCompleted: true));
      await nutritionRepo.addMeal(
        userId: p.id,
        mealType: MealType.breakfast,
        facts: const NutritionFacts(
          name: 'Phở bò tái chín',
          calories: 480,
          proteinG: 28.0,
          carbsG: 58.0,
          fatG: 14.0,
          source: 'ai',
        ),
      );
      await nutritionCubit.loadTodayMeals(p.id, profile: p);
    });

    final rootKey = GlobalKey();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: nutritionCubit),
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

    // 1. Online Cloud Vision (Gemini Vision) confirm & edit dialog
    await tester.tap(find.text('Chụp ảnh phân tích món ăn AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn ảnh từ thư viện'));
    await _saveShot(
      tester,
      rootKey,
      '$outDir/issue6_1_ai_vision_online_confirm.png',
    );
    await tester.tap(find.text('Lưu'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    // 2. Offline Smart Fallback confirm & edit dialog
    await tester.tap(find.text('Chụp ảnh phân tích món ăn AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn ảnh từ thư viện'));
    await _saveShot(
      tester,
      rootKey,
      '$outDir/issue6_2_ai_vision_offline_confirm.png',
    );
    await tester.tap(find.text('Lưu'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    // 3. NutritionPage after saving Online + Offline AI Vision meals
    await _saveShot(
      tester,
      rootKey,
      '$outDir/issue6_3_ai_vision_saved_meals.png',
    );
    await tester.pump(const Duration(milliseconds: 600));

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await nutritionCubit.close();
      await db.close();
    });
  });
}
