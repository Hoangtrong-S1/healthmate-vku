import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/pages/ai_coach_page.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_state.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/app_shell_page.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/profile_page.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/repositories/nutrition_repository_impl.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/pages/nutrition_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class _Offline implements ConnectivityService {
  @override
  Future<bool> get isOnline async => false;

  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

/// QA tự động cho Issue #5: hiển thị 5 tab trên màn hình nhỏ ở Light/Dark
/// (không RenderFlex overflow) và kiểm thử chức năng trang Hồ sơ.
void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late SharedPreferences prefs;
  late AuthCubit authCubit;
  late HealthCubit healthCubit;
  late NutritionCubit nutritionCubit;
  late AiCoachCubit coachCubit;
  late ThemeCubit themeCubit;
  late WaterCupCubit waterCupCubit;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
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
    nutritionCubit = NutritionCubit(
      repository: NutritionRepositoryImpl(
        localDataSource: NutritionLocalDataSource(db),
        openFoodFacts: OpenFoodFactsDataSource(),
        uuid: const Uuid(),
      ),
      scanner: MlKitFoodScannerService(),
      prefs: prefs,
    );
    coachCubit = AiCoachCubit(
      repository: AiCoachRepositoryImpl(
        connectivity: _Offline(),
        uuid: const Uuid(),
      ),
      uuid: const Uuid(),
      prefs: prefs,
    );
    themeCubit = ThemeCubit(prefs);
    waterCupCubit = WaterCupCubit(prefs);

    // Tên dài để bắt lỗi tràn chữ.
    await authCubit.continueOfflineGuest(
      fullName: 'Nguyễn Huỳnh Văn Tùng Sinh Viên VKU',
    );
    await authCubit.saveProfile(
      authCubit.currentProfile!.copyWith(onboardingCompleted: true),
    );
    await healthCubit.loadDashboard(authCubit.currentProfile!.id);
  });

  tearDown(() async {
    await authCubit.close();
    await healthCubit.close();
    await nutritionCubit.close();
    await coachCubit.close();
    await themeCubit.close();
    await waterCupCubit.close();
    await db.close();
  });

  Widget app(Widget home) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: themeCubit),
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: waterCupCubit),
          BlocProvider.value(value: nutritionCubit),
          BlocProvider.value(value: coachCubit),
        ],
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, mode) => MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            home: home,
          ),
        ),
      );

  const tabs = ['Hôm nay', 'Ăn uống', 'Tập luyện', 'AI Coach', 'Hồ sơ'];
  const screens = {
    'nhỏ 320x568': Size(320, 568),
    'phổ biến 360x640': Size(360, 640),
  };

  for (final screen in screens.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
          '5 tab hiển thị không tràn bố cục — màn hình ${screen.key}, ${mode.name}',
          (tester) async {
        tester.view.physicalSize = screen.value;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await themeCubit.setThemeMode(mode);

        await tester.pumpWidget(
          app(
            const AppShellPage(
              nutritionTab: NutritionPage(),
              aiCoachTab: AiCoachPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final tab in tabs) {
          await tester.tap(
            find.descendant(
              of: find.byType(NavigationBar),
              matching: find.text(tab),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Tab "$tab" lỗi trên ${screen.key} (${mode.name})',
          );
        }
        expect(
          Theme.of(tester.element(find.byType(NavigationBar))).brightness,
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );

        // Cho các truy vấn SQLite (chạy trên isolate thật) hoàn tất rồi xả timer.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)),
        );
        await tester.pump(const Duration(seconds: 11));
      });
    }
  }

  testWidgets(
      'Hồ sơ: cập nhật mục tiêu (có giới hạn), đổi theme, đăng xuất & đăng nhập lại',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const Scaffold(body: ProfilePage())));
    await tester.pumpAndSettle();

    // 1) Cập nhật mục tiêu nước / calo / ngủ — giá trị vượt ngưỡng bị chặn.
    await tester.tap(find.text('Mục tiêu hằng ngày'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nước uống (ml)'),
      '99999',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Calo (kcal)'), '2100');
    await tester.enterText(
      find.widgetWithText(TextField, 'Giấc ngủ (giờ)'),
      '8',
    );
    await tester.runAsync(() async {
      final saved = authCubit.stream
          .firstWhere((s) => s is AuthAuthenticated)
          .timeout(const Duration(seconds: 5));
      await tester.tap(find.text('Lưu'));
      await saved;
    });
    await tester.pumpAndSettle();

    final p = authCubit.currentProfile!;
    expect(p.dailyWaterGoalMl, 8000);
    expect(p.dailyCalorieGoal, 2100);
    expect(p.dailySleepGoalHours, 8.0);
    expect(find.textContaining('8000 ml nước · 2100 kcal · 8.0h ngủ'), findsOneWidget);

    // 2) Đổi giao diện tối và lưu vào SharedPreferences.
    await tester.tap(find.text('Giao diện tối (Dark Mode)'));
    await tester.pumpAndSettle();
    expect(themeCubit.state, ThemeMode.dark);
    expect(prefs.getString('healthmate_theme_mode'), 'dark');
    expect(ThemeCubit(prefs).state, ThemeMode.dark);

    // 3) Đăng xuất.
    await tester.scrollUntilVisible(find.text('Đăng xuất'), 200);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final out = authCubit.stream
          .firstWhere((s) => s is AuthUnauthenticated)
          .timeout(const Duration(seconds: 5));
      await tester.tap(find.text('Đăng xuất'));
      await out;
    });
    await tester.pumpAndSettle();
    expect(authCubit.currentProfile, isNull);

    // 4) Đăng nhập lại (chế độ Offline) -> dữ liệu hồ sơ vẫn còn trong SQLite.
    await tester.runAsync(() => authCubit.continueOfflineGuest());
    expect(authCubit.state, isA<AuthAuthenticated>());
    expect(authCubit.currentProfile!.dailyWaterGoalMl, 8000);
    expect(authCubit.currentProfile!.dailyCalorieGoal, 2100);
  });
}
