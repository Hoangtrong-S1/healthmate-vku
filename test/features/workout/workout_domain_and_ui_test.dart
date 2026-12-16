import 'package:flutter/material.dart';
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
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/workout_hub_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

void main() {
  sqfliteFfiInit();

  test('WeeklyWorkoutStats calculates streak, weekly totals & 7-day trend', () {
    final anchor = DateTime(2026, 12, 16, 10, 0);
    final workouts = [
      WorkoutLog(
        id: '1',
        userId: 'u1',
        activityType: 'Chạy bộ',
        durationSeconds: 1800,
        caloriesBurned: 280,
        loggedAt: DateTime(2026, 12, 16, 7, 30),
      ),
      WorkoutLog(
        id: '2',
        userId: 'u1',
        activityType: 'Gym',
        durationSeconds: 2400,
        caloriesBurned: 220,
        loggedAt: DateTime(2026, 12, 15, 18, 0),
      ),
      WorkoutLog(
        id: '3',
        userId: 'u1',
        activityType: 'HIIT',
        durationSeconds: 900,
        caloriesBurned: 150,
        loggedAt: DateTime(2026, 12, 14, 17, 0),
      ),
    ];

    final stats = WeeklyWorkoutStats.fromWorkouts(workouts, anchor: anchor);
    expect(stats.sessionsThisWeek, 3);
    expect(stats.minutesThisWeek, 85);
    expect(stats.caloriesThisWeek, 650);
    expect(stats.streakDays, 3);
    expect(stats.activeWeekdays, containsAll([1, 2, 3]));
    expect(stats.dailyMinutesTrend.length, 7);
    expect(stats.dailyMinutesTrend.last.value, 30.0);
  });

  test('GymAnalyticsEngine computes Epley 1RM, PR badges, Previous & Muscle sets',
      () {
    const setEntry = ExerciseSetEntry(
      setNumber: 1,
      reps: 10,
      weightKg: 60,
      completed: true,
    );
    // Epley: 60 * (1 + 10/30) = 80.0
    expect(setEntry.volume, 600);
    expect(setEntry.estimated1RM, closeTo(80.0, 0.1));

    const prevMeta = WorkoutSessionMeta(
      mode: 'gym',
      rpe: 4,
      routineTitle: 'Push Day',
      exercises: [
        LoggedExerciseDetail(
          exerciseName: 'Đẩy ngực tạ đòn (Barbell Bench Press)',
          muscleGroup: 'Ngực',
          sets: [
            ExerciseSetEntry(
              setNumber: 1,
              reps: 10,
              weightKg: 50,
              completed: true,
            ),
            ExerciseSetEntry(
              setNumber: 2,
              reps: 8,
              weightKg: 55,
              completed: true,
            ),
          ],
        ),
      ],
    );

    final history = [
      WorkoutLog(
        id: 'g1',
        userId: 'u1',
        activityType: 'Gym',
        durationSeconds: 2700,
        caloriesBurned: 260,
        note: prevMeta.encode(),
        loggedAt: DateTime(2026, 12, 15, 18, 0),
      ),
    ];

    final prevSets = GymAnalyticsEngine.lastSessionSets(
      'Đẩy ngực tạ đòn (Barbell Bench Press)',
      history,
    );
    expect(prevSets.length, 2);
    expect(prevSets.last.weightKg, 55);

    // New session beats max weight (60 > 55) -> triggers PR badge
    final newPrs = GymAnalyticsEngine.detectNewPrBadges(
      const [
        LoggedExerciseDetail(
          exerciseName: 'Đẩy ngực tạ đòn (Barbell Bench Press)',
          muscleGroup: 'Ngực',
          sets: [setEntry],
        ),
      ],
      history,
    );
    expect(newPrs.length, 1);
    expect(newPrs.first, contains('PR tạ mới'));

    final muscleSets = GymAnalyticsEngine.weeklyMuscleSets(
      history,
      anchor: DateTime(2026, 12, 16),
    );
    expect(muscleSets['Ngực'], 2);
  });

  test('WorkoutCatalog provides 30+ Gym exercises and 6 Split Templates', () {
    expect(WorkoutCatalog.exercises.length, greaterThanOrEqualTo(30));
    expect(WorkoutCatalog.defaultGymTemplates.length, 6);
  });

  testWidgets('WorkoutHubPage switches smoothly across Gym, Cardio & Analytics',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late AppDatabase db;
    late AuthCubit authCubit;
    late HealthCubit healthCubit;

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

      await authCubit.continueOfflineGuest();
      final p = authCubit.currentProfile!;
      await authCubit.saveProfile(p.copyWith(onboardingCompleted: true));
      await healthCubit.loadDashboard(p.id);
    });

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: authCubit),
          BlocProvider.value(value: healthCubit),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: WorkoutHubPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Subtab 1: Gym
    expect(find.text('Buổi tập Gym mới'), findsOneWidget);
    expect(find.text('Giáo án Gym chuẩn (Split Templates)'), findsOneWidget);

    // Subtab 2: Cardio
    await tester.tap(find.text('Cardio'));
    await tester.pumpAndSettle();
    expect(find.text('HIIT / Tabata'), findsOneWidget);

    // Subtab 3: Thống kê
    await tester.tap(find.text('Thống kê'));
    await tester.pumpAndSettle();
    expect(find.text('Mục tiêu tuần này'), findsOneWidget);
    expect(find.text('Cân bằng nhóm cơ tuần này'), findsOneWidget);

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await db.close();
    });
  });
}
