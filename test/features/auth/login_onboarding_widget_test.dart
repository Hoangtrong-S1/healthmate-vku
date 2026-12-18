import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/router/app_router.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_state.dart';
import 'package:healthmate_vku/features/auth/presentation/pages/login_page.dart';
import 'package:healthmate_vku/features/auth/presentation/pages/onboarding_page.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/dashboard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late AuthCubit authCubit;
  late HealthCubit healthCubit;
  late WaterCupCubit waterCupCubit;
  late GoRouter router;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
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

    waterCupCubit = WaterCupCubit(prefs);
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

    // Người dùng mới: chưa có phiên đăng nhập.
    await authCubit.checkSession();
    router = createAppRouter(
      authCubit: authCubit,
      homeBuilder: () => Scaffold(body: DashboardPage(onJumpToTab: (_) {})),
    );
  });

  tearDown(() async {
    router.dispose();
    await authCubit.close();
    await healthCubit.close();
    await waterCupCubit.close();
    await db.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: waterCupCubit),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Bấm [finder] rồi chờ AuthCubit phát ra state thỏa [until] (DB thật chạy
  /// trên isolate nên cần runAsync).
  Future<void> tapAndAwaitAuth(
    WidgetTester tester,
    Finder finder,
    bool Function(AuthState) until,
  ) async {
    await tester.runAsync(() async {
      final done = authCubit.stream
          .firstWhere(until)
          .timeout(const Duration(seconds: 5));
      await tester.tap(finder);
      await done;
    });
    await tester.pumpAndSettle();
  }

  testWidgets('LoginPage validates email/password and toggles sign-up mode',
      (tester) async {
    await pumpApp(tester);
    expect(find.byType(LoginPage), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();
    expect(find.text('Email không hợp lệ'), findsOneWidget);
    expect(find.text('Mật khẩu tối thiểu 6 ký tự'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'sinhvien@vku.udn.vn',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Mật khẩu'),
      '123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pump();
    expect(find.text('Email không hợp lệ'), findsNothing);
    expect(find.text('Mật khẩu tối thiểu 6 ký tự'), findsOneWidget);

    await tester.tap(find.text('Chưa có tài khoản? Đăng ký ngay'));
    await tester.pump();
    expect(find.widgetWithText(TextFormField, 'Họ và tên'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Đăng ký'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Đăng ký'));
    await tester.pump();
    expect(find.text('Nhập tối thiểu 2 ký tự'), findsOneWidget);
    expect(authCubit.state, isA<AuthUnauthenticated>());
  });

  testWidgets(
      'New user: Offline guest -> 3-step Onboarding (validated) -> Dashboard',
      (tester) async {
    await pumpApp(tester);

    await tapAndAwaitAuth(
      tester,
      find.text('Tiếp tục chế độ Offline (Demo)'),
      (s) => s is AuthNeedsOnboarding,
    );
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.text('Bước 1 / 3'), findsOneWidget);

    // Bước 1: tên không hợp lệ -> không cho đi tiếp.
    final nameField = find.byKey(const ValueKey('onboarding-name-field'));
    final next = find.byKey(const ValueKey('onboarding-next-button'));
    await tester.enterText(nameField, ' ');
    await tester.tap(next);
    await tester.pump();
    expect(find.text('Tên hiển thị cần tối thiểu 2 ký tự'), findsOneWidget);
    expect(find.text('Bước 1 / 3'), findsOneWidget);

    await tester.enterText(nameField, 'Tùng VKU');
    await tester.pump();
    expect(find.text('Tên hiển thị cần tối thiểu 2 ký tự'), findsNothing);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Bước 2 / 3'), findsOneWidget);

    // Bước 2: BMI tính đúng với 170 cm / 65 kg.
    expect(find.text('BMI hiện tại: 22.5'), findsOneWidget);

    // Kéo mục tiêu về mức tối thiểu 35 kg -> BMI 12.1 < 18.5 -> báo lỗi & chặn.
    final targetSlider = find.byKey(const ValueKey('onboarding-target-slider'));
    await tester.drag(targetSlider, const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-body-error')), findsOneWidget);
    expect(find.textContaining('Mục tiêu quá thấp'), findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Bước 2 / 3'), findsOneWidget);

    // Chạm giữa thanh trượt -> ~87.5 kg -> hợp lệ.
    await tester.tap(targetSlider);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-body-error')), findsNothing);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Bước 3 / 3'), findsOneWidget);
    expect(find.text('${UserProfile.recommendedWaterMl(65)} ml'), findsOneWidget);
    expect(find.textContaining('BMI hiện tại: 22.5'), findsOneWidget);

    // Hoàn tất -> chuyển thẳng vào Dashboard.
    await tapAndAwaitAuth(
      tester,
      find.text('Bắt đầu ngay'),
      (s) => s is AuthAuthenticated,
    );
    expect(find.byType(OnboardingPage), findsNothing);
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(find.text('Xin chào, Tùng VKU'), findsOneWidget);

    final saved = authCubit.currentProfile!;
    expect(saved.onboardingCompleted, isTrue);
    expect(saved.fullName, 'Tùng VKU');
    expect(saved.targetWeightKg, inInclusiveRange(80, 95));
    expect(saved.dailyWaterGoalMl, UserProfile.recommendedWaterMl(65));
    expect(
      saved.dailyCalorieGoal,
      UserProfile.recommendedCalories(65, saved.targetWeightKg),
    );
  });

  testWidgets('"Bỏ qua" corrects an unsafe target weight before saving',
      (tester) async {
    await pumpApp(tester);
    await tapAndAwaitAuth(
      tester,
      find.text('Tiếp tục chế độ Offline (Demo)'),
      (s) => s is AuthNeedsOnboarding,
    );

    await tester.tap(find.byKey(const ValueKey('onboarding-next-button')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('onboarding-target-slider')),
      const Offset(-2000, 0),
    );
    await tester.pumpAndSettle();

    await tapAndAwaitAuth(
      tester,
      find.text('Bỏ qua'),
      (s) => s is AuthAuthenticated,
    );
    expect(find.byType(DashboardPage), findsOneWidget);
    // 170 cm -> mục tiêu tối thiểu an toàn 53.5 kg (BMI 18.5).
    expect(authCubit.currentProfile!.targetWeightKg, 53.5);
  });
}
