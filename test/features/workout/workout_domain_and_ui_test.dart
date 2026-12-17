import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/di/service_locator.dart';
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
import 'package:healthmate_vku/features/workout/data/datasources/gym_template_storage.dart';
import 'package:healthmate_vku/features/workout/domain/catalog/workout_catalog.dart';
import 'package:healthmate_vku/features/workout/domain/entities/workout_entities.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/active_gym_session_page.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/workout_hub_page.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/gym_sheets.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/hiit_interval_card.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/post_workout_sheet.dart';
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

  test('GymTemplateStorage saves, updates, loads & deletes custom templates',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final storage = GymTemplateStorage(prefs);

    expect(storage.loadCustomTemplates(), isEmpty);

    const tpl1 = GymTemplate(
      id: 'custom_1',
      title: 'Ngực & Vai tại trọ',
      subtitle: '2 bài tập',
      splitTag: 'Tự tạo',
      exerciseIds: ['push_up', 'db_shoulder_press'],
      isCustom: true,
    );
    const tpl2 = GymTemplate(
      id: 'custom_2',
      title: 'Lưng & Tay trước',
      subtitle: '2 bài tập',
      splitTag: 'Tự tạo',
      exerciseIds: ['lat_pulldown', 'db_bicep_curl'],
      isCustom: true,
    );

    await storage.saveTemplate(tpl1);
    await storage.saveTemplate(tpl2);
    var loaded = storage.loadCustomTemplates();
    expect(loaded.length, 2);
    expect(loaded.first.id, 'custom_2');

    // Saving same id replaces existing without duplicating
    const tpl1Updated = GymTemplate(
      id: 'custom_1',
      title: 'Ngực & Vai (Cập nhật)',
      subtitle: '3 bài tập',
      splitTag: 'Tự tạo',
      exerciseIds: ['push_up', 'db_shoulder_press', 'lateral_raise'],
      isCustom: true,
    );
    await storage.saveTemplate(tpl1Updated);
    loaded = storage.loadCustomTemplates();
    expect(loaded.length, 2);
    expect(loaded.first.title, 'Ngực & Vai (Cập nhật)');
    expect(loaded.first.exerciseIds.length, 3);

    // Delete custom_2
    await storage.deleteTemplate('custom_2');
    loaded = storage.loadCustomTemplates();
    expect(loaded.length, 1);
    expect(loaded.single.id, 'custom_1');
  });

  test(
      'Epley 1RM edge cases & detectNewPrBadges detect weight PR, 1RM PR & first milestone',
      () {
    // 1 rep = exact weight; 0 weight or 0 reps = 0
    expect(
      const ExerciseSetEntry(
        setNumber: 1,
        reps: 1,
        weightKg: 100,
        completed: true,
      ).estimated1RM,
      100.0,
    );
    expect(
      const ExerciseSetEntry(
        setNumber: 1,
        reps: 12,
        weightKg: 0,
        completed: true,
      ).estimated1RM,
      0.0,
    );
    expect(
      const ExerciseSetEntry(
        setNumber: 1,
        reps: 0,
        weightKg: 60,
        completed: true,
      ).estimated1RM,
      0.0,
    );

    // History has 60kg x 8 -> 1RM = 60 * (1 + 8/30) = 76.0
    final history = [
      WorkoutLog(
        id: 'h1',
        userId: 'u1',
        activityType: 'Gym',
        durationSeconds: 1800,
        caloriesBurned: 180,
        note: const WorkoutSessionMeta(
          mode: 'gym',
          rpe: 4,
          exercises: [
            LoggedExerciseDetail(
              exerciseName: 'Đẩy ngực tạ đòn (Barbell Bench Press)',
              muscleGroup: 'Ngực',
              sets: [
                ExerciseSetEntry(
                  setNumber: 1,
                  reps: 8,
                  weightKg: 60,
                  completed: true,
                ),
              ],
            ),
          ],
        ).encode(),
        loggedAt: DateTime(2026, 12, 15),
      ),
    ];

    // Same max weight (60kg) but more reps (12 -> 1RM = 84.0) => PR 1RM
    final pr1Rm = GymAnalyticsEngine.detectNewPrBadges(
      const [
        LoggedExerciseDetail(
          exerciseName: 'Đẩy ngực tạ đòn (Barbell Bench Press)',
          muscleGroup: 'Ngực',
          sets: [
            ExerciseSetEntry(
              setNumber: 1,
              reps: 12,
              weightKg: 60,
              completed: true,
            ),
          ],
        ),
      ],
      history,
    );
    expect(pr1Rm.single, contains('PR 1RM'));

    // Brand new exercise => Mốc đầu tiên
    final firstMilestone = GymAnalyticsEngine.detectNewPrBadges(
      const [
        LoggedExerciseDetail(
          exerciseName: 'Squat tạ đòn (Barbell Back Squat)',
          muscleGroup: 'Chân & Mông',
          sets: [
            ExerciseSetEntry(
              setNumber: 1,
              reps: 8,
              weightKg: 80,
              completed: true,
            ),
          ],
        ),
      ],
      history,
    );
    expect(firstMilestone.single, contains('Mốc đầu tiên'));
  });

  testWidgets(
      'Cardio stopwatch flow: Start -> Pause -> Resume -> Finish saves MET calories without controller errors',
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
      await authCubit.saveProfile(
        p.copyWith(onboardingCompleted: true, weightKg: 65),
      );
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

    // Switch to Cardio subtab
    await tester.tap(find.text('Cardio'));
    await tester.pumpAndSettle();

    // Start stopwatch -> advance 120s
    await tester.tap(find.text('Bắt đầu'));
    await tester.pump(const Duration(seconds: 120));
    expect(find.text('02:00'), findsOneWidget);

    // Pause -> verify timer stays at 02:00
    await tester.tap(find.text('Tạm dừng'));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('02:00'), findsOneWidget);
    expect(find.text('Tiếp tục'), findsOneWidget);

    // Resume -> advance 60s (total 180s = 03:00)
    await tester.tap(find.text('Tiếp tục'));
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('03:00'), findsOneWidget);

    // Finish -> opens PostWorkoutSummarySheet with MET kcal: 8.5 * 65 * (180/3600) = 28
    await tester.tap(find.text('Hoàn tất'));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn tất buổi tập!'), findsOneWidget);
    expect(find.text('28 kcal'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Chạy nhẹ quanh KTX');
    await tester.tap(find.text('Lưu vào lịch sử'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(healthCubit.state.recentWorkouts.length, 1);
    final saved = healthCubit.state.recentWorkouts.first;
    expect(saved.activityType, 'Chạy bộ');
    expect(saved.durationSeconds, 180);
    expect(saved.caloriesBurned, 28);

    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await db.close();
    });
  });

  testWidgets(
      'Fast BottomSheet & Dialog dismissal never throws TextEditingController disposed error',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  onPressed: () => showPostWorkoutSummarySheet(
                    context,
                    activityType: 'Chạy bộ',
                    durationSeconds: 600,
                    caloriesBurned: 92,
                    modeLabel: 'Tự do',
                  ),
                  child: const Text('OpenSummary'),
                ),
                ElevatedButton(
                  onPressed: () => showCreateGymTemplateSheet(context),
                  child: const Text('OpenTemplate'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ActiveGymSessionPage(
                        sessionTitle: 'Quick Gym',
                        initialExercises: [
                          WorkoutCatalog.byId('barbell_bench_press'),
                        ],
                        history: const [],
                      ),
                    ),
                  ),
                  child: const Text('OpenGym'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // 1. Open PostWorkoutSummarySheet, type, and dismiss immediately
    await tester.tap(find.text('OpenSummary'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ghi chú nhanh');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // 2. Open CreateGymTemplateSheet, type, and dismiss immediately
    await tester.tap(find.text('OpenTemplate'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mẫu nhanh');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // 3. Open ActiveGymSessionPage -> open EditSetDialog -> type -> dismiss fast
    await tester.tap(find.text('OpenGym'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('40kg × 8').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();

    // Pop ActiveGymSessionPage so its periodic session timer is disposed cleanly
    Navigator.of(tester.element(find.byType(ActiveGymSessionPage))).pop();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'WorkoutHubPage creates, persists & deletes Custom Gym Template in GymTemplateStorage',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    late AppDatabase db;
    late AuthCubit authCubit;
    late HealthCubit healthCubit;

    await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      if (sl.isRegistered<SharedPreferences>()) {
        sl.unregister<SharedPreferences>();
      }
      sl.registerSingleton<SharedPreferences>(prefs);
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

    expect(find.text('Mẫu buổi tập của tôi (0)'), findsOneWidget);

    await tester.tap(find.text('Tạo mẫu riêng'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Push Tại Trọ');
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pump();
    await tester.tap(find.text('Lưu mẫu buổi tập'));
    await tester.pumpAndSettle();

    expect(find.text('Mẫu buổi tập của tôi (1)'), findsOneWidget);
    expect(find.text('Push Tại Trọ'), findsOneWidget);

    // Delete custom template
    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();
    expect(find.text('Mẫu buổi tập của tôi (0)'), findsOneWidget);

    if (sl.isRegistered<SharedPreferences>()) {
      sl.unregister<SharedPreferences>();
    }
    await tester.runAsync(() async {
      await authCubit.close();
      await healthCubit.close();
      await db.close();
    });
  });

  testWidgets(
      'HiitIntervalCard pauses, resumes & completes without timer leaks',
      (tester) async {
    int? savedSeconds;
    int? savedRounds;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: HiitIntervalCard(
              onFinishSession: ({
                required int totalSeconds,
                required int roundsCompleted,
              }) async {
                savedSeconds = totalSeconds;
                savedRounds = roundsCompleted;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Bắt đầu HIIT'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('28s'), findsOneWidget);

    await tester.tap(find.text('Tạm dừng'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('28s'), findsOneWidget);

    await tester.tap(find.text('Tiếp tục'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('26s'), findsOneWidget);

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(savedSeconds, 4);
    expect(savedRounds, 1);
  });
}
