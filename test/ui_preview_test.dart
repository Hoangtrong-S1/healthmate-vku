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
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/repositories/nutrition_repository_impl.dart';
import 'package:healthmate_vku/features/nutrition/domain/entities/meal_log.dart';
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

Future<void> _loadRealFonts() async {
  final fontFiles = <String, List<String>>{
    'Roboto': [
      r'C:\Windows\Fonts\segoeui.ttf',
      r'C:\Windows\Fonts\segoeuib.ttf',
    ],
    'MaterialIcons': [
      r'C:\Users\hoang\develop\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
    ],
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
}
