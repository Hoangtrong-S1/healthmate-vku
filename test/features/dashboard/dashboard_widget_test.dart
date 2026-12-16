import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/pages/ai_coach_page.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/dashboard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

class _AlwaysOffline implements ConnectivityService {
  @override
  Future<bool> get isOnline async => false;

  @override
  Stream<bool> get onStatusChanged => const Stream.empty();
}

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late AuthCubit authCubit;
  late HealthCubit healthCubit;
  late AiCoachCubit coachCubit;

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

    coachCubit = AiCoachCubit(
      repository: AiCoachRepositoryImpl(
        connectivity: _AlwaysOffline(),
        uuid: const Uuid(),
      ),
      uuid: const Uuid(),
    );

    await authCubit.continueOfflineGuest(fullName: 'Trọng VKU');
    final profile = authCubit.currentProfile!;
    await authCubit.saveProfile(profile.copyWith(onboardingCompleted: true));
    await healthCubit.loadDashboard(profile.id);
  });

  tearDown(() async {
    await authCubit.close();
    await healthCubit.close();
    await coachCubit.close();
    await db.close();
  });

  testWidgets('DashboardPage quick +250 ml button updates water intake live',
      (tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: DashboardPage(onJumpToTab: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Xin chào, Trọng VKU'), findsOneWidget);
    expect(find.textContaining('0 / 2250 ml'), findsOneWidget);

    await tester.runAsync(() async {
      final done = healthCubit.stream
          .firstWhere((s) => (s.summary?.waterMl ?? 0) == 250)
          .timeout(const Duration(seconds: 5));
      await tester.tap(find.text('+250 ml'));
      await done;
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('250 / 2250 ml'), findsOneWidget);
  });

  testWidgets('AiCoachPage responds to quick prompt using grounded user data',
      (tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
          BlocProvider.value(value: coachCubit),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: AiCoachPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chấm điểm sức khỏe hôm nay').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Báo cáo Sức khỏe'), findsOneWidget);
    expect(find.text('+250 ml nước ngay'), findsOneWidget);
  });
}
