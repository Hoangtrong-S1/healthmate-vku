import 'package:fl_chart/fl_chart.dart';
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
import 'package:healthmate_vku/features/workout/presentation/pages/active_gym_session_page.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/workout_hub_page.dart';
import 'package:healthmate_vku/features/workout/presentation/widgets/gym_analytics_section.dart';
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

  test(
      'WorkoutCatalog provides 40+ Gym exercises, 3-step guides & 7 Split Templates',
      () {
    expect(WorkoutCatalog.exercises.length, greaterThanOrEqualTo(40));
    expect(WorkoutCatalog.defaultGymTemplates.length, 7);

    final homeTemplate = WorkoutCatalog.defaultGymTemplates
        .where((t) => t.id == 'home_dumbbell')
        .firstOrNull;
    expect(homeTemplate, isNotNull);
    expect(homeTemplate!.splitTag, 'Tại nhà');
    expect(homeTemplate.exerciseIds.length, greaterThanOrEqualTo(5));

    const newIds = [
      'db_floor_press',
      'chin_up',
      'pike_push_up',
      'wrist_curl',
      'reverse_wrist_curl',
      'bulgarian_split_squat',
      'db_rdl',
      'seated_calf_raise',
    ];
    for (final id in newIds) {
      final ex = WorkoutCatalog.byId(id);
      expect(ex.id, id);
      expect(ex.steps.length, 3);
      expect(ex.commonMistake, isNotEmpty);
    }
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

  test('WorkoutSessionMeta.matchesHistoryFilter separates Tất cả, Gym, Cardio, HIIT',
      () {
    final gymLog = WorkoutLog(
      id: '1',
      userId: 'u1',
      activityType: 'Gym',
      durationSeconds: 1800,
      caloriesBurned: 200,
      loggedAt: DateTime(2026, 12, 16),
    );
    final runLog = WorkoutLog(
      id: '2',
      userId: 'u1',
      activityType: 'Chạy bộ',
      durationSeconds: 1200,
      caloriesBurned: 180,
      loggedAt: DateTime(2026, 12, 16),
    );
    final bikeLog = WorkoutLog(
      id: '3',
      userId: 'u1',
      activityType: 'Đạp xe',
      durationSeconds: 1500,
      caloriesBurned: 190,
      loggedAt: DateTime(2026, 12, 16),
    );
    final hiitLog = WorkoutLog(
      id: '4',
      userId: 'u1',
      activityType: 'HIIT',
      durationSeconds: 900,
      caloriesBurned: 150,
      loggedAt: DateTime(2026, 12, 16),
    );

    expect(WorkoutSessionMeta.matchesHistoryFilter(gymLog, 'Tất cả'), isTrue);
    expect(WorkoutSessionMeta.matchesHistoryFilter(gymLog, 'Gym'), isTrue);
    expect(WorkoutSessionMeta.matchesHistoryFilter(gymLog, 'Cardio'), isFalse);
    expect(WorkoutSessionMeta.matchesHistoryFilter(runLog, 'Cardio'), isTrue);
    expect(WorkoutSessionMeta.matchesHistoryFilter(bikeLog, 'Cardio'), isTrue);
    expect(WorkoutSessionMeta.matchesHistoryFilter(hiitLog, 'HIIT'), isTrue);
    expect(WorkoutSessionMeta.matchesHistoryFilter(hiitLog, 'Cardio'), isFalse);
  });

  for (final isDark in [false, true]) {
    testWidgets(
      'Workout history filters (Tất cả/Gym/Cardio/HIIT), detail sheet & delete confirm work in ${isDark ? "Dark" : "Light"} mode',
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

          await healthCubit.logWorkout(
            userId: p.id,
            activityType: 'Gym',
            durationSeconds: 2400,
            userWeightKg: 65,
            note: const WorkoutSessionMeta(
              mode: 'gym',
              rpe: 4,
              routineTitle: 'Push Day Test',
              prBadges: ['PR tạ mới: Đẩy ngực (60.0 kg)'],
              exercises: [
                LoggedExerciseDetail(
                  exerciseName: 'Đẩy ngực tạ đòn (Barbell Bench Press)',
                  muscleGroup: 'Ngực',
                  sets: [
                    ExerciseSetEntry(
                      setNumber: 1,
                      reps: 12,
                      weightKg: 40,
                      completed: true,
                      setType: SetType.warmup,
                    ),
                    ExerciseSetEntry(
                      setNumber: 2,
                      reps: 8,
                      weightKg: 60,
                      completed: true,
                      setType: SetType.normal,
                    ),
                  ],
                ),
              ],
            ).encode(),
          );
          await healthCubit.logWorkout(
            userId: p.id,
            activityType: 'Chạy bộ',
            durationSeconds: 1200,
            userWeightKg: 65,
          );
          await healthCubit.logWorkout(
            userId: p.id,
            activityType: 'HIIT',
            durationSeconds: 600,
            userWeightKg: 65,
          );
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider.value(value: authCubit),
              BlocProvider.value(value: healthCubit),
            ],
            child: MaterialApp(
              theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const Scaffold(body: WorkoutHubPage()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Thống kê'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.widgetWithText(FilterChip, 'HIIT'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Lịch sử tập luyện (3)'), findsOneWidget);

        // Filter Gym
        await tester.tap(find.widgetWithText(FilterChip, 'Gym'));
        await tester.pumpAndSettle();
        expect(find.text('Lịch sử tập luyện (1)'), findsOneWidget);
        expect(find.text('Push Day Test'), findsOneWidget);

        // Open Gym detail BottomSheet
        await tester.tap(find.text('Push Day Test'));
        await tester.pumpAndSettle();
        expect(find.text('Tổng Volume: 960 kg'), findsOneWidget);
        expect(find.text('H1 (W): 40kg × 12'), findsOneWidget);
        expect(find.text('H2 (N): 60kg × 8'), findsOneWidget);
        expect(find.textContaining('PR tạ mới:'), findsOneWidget);

        // Close sheet via barrier tap
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();

        // Filter Cardio & HIIT
        await tester.tap(find.widgetWithText(FilterChip, 'Cardio'));
        await tester.pumpAndSettle();
        expect(find.text('Lịch sử tập luyện (1)'), findsOneWidget);
        expect(find.text('Chạy bộ'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, 'HIIT'));
        await tester.pumpAndSettle();
        expect(find.text('Lịch sử tập luyện (1)'), findsOneWidget);

        // Delete with confirmation dialog (Cancel then Confirm)
        await tester.tap(find.byIcon(Icons.delete_outline).first);
        await tester.pumpAndSettle();
        expect(find.text('Xóa buổi tập?'), findsOneWidget);

        await tester.tap(find.text('Hủy'));
        await tester.pumpAndSettle();
        expect(find.text('Lịch sử tập luyện (1)'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.delete_outline).first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
        await tester.pumpAndSettle();
        expect(find.text('Lịch sử tập luyện (0)'), findsOneWidget);

        await tester.runAsync(() async {
          await authCubit.close();
          await healthCubit.close();
          await db.close();
        });
      },
    );
  }

  testWidgets(
      'ActiveGymSessionPage cycles SetType N/W/D/F, adjusts ±2.5kg, runs Rest Timer & detects PR',
      (tester) async {
    ActiveGymSessionResult? sessionResult;
    final history = [
      WorkoutLog(
        id: 'prev1',
        userId: 'u1',
        activityType: 'Gym',
        durationSeconds: 1800,
        caloriesBurned: 200,
        note: const WorkoutSessionMeta(
          mode: 'gym',
          rpe: 3,
          routineTitle: 'Home Dumbbell',
          exercises: [
            LoggedExerciseDetail(
              exerciseName: 'Đẩy ngực nằm sàn tạ đơn (DB Floor Press)',
              muscleGroup: 'Ngực',
              sets: [
                ExerciseSetEntry(
                  setNumber: 1,
                  reps: 10,
                  weightKg: 12,
                  completed: true,
                ),
              ],
            ),
          ],
        ).encode(),
        loggedAt: DateTime(2026, 12, 15, 18, 0),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  sessionResult =
                      await Navigator.of(context).push<ActiveGymSessionResult>(
                    MaterialPageRoute(
                      builder: (_) => ActiveGymSessionPage(
                        sessionTitle: 'Home Dumbbell',
                        initialExercises: [
                          WorkoutCatalog.byId('db_floor_press'),
                        ],
                        history: history,
                      ),
                    ),
                  );
                },
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('12kg × 10'), findsAtLeastNWidgets(2));

    // Cycle SetType: N ('1') -> W -> D -> F -> N ('1')
    await tester.tap(find.text('1').first);
    await tester.pump();
    expect(find.text('W'), findsOneWidget);

    await tester.tap(find.text('W'));
    await tester.pump();
    expect(find.text('D'), findsOneWidget);

    await tester.tap(find.text('D'));
    await tester.pump();
    expect(find.text('F'), findsOneWidget);

    // Adjust weight by +2.5kg (12 -> 14.5) and -2.5kg -> +2.5kg
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(find.text('14.5kg × 10'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.remove).first);
    await tester.pump();
    expect(find.text('12kg × 10'), findsAtLeastNWidgets(2));

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(find.text('14.5kg × 10'), findsOneWidget);

    // Check set completed -> opens Rest Timer bar
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(find.textContaining('Nghỉ giữa hiệp:'), findsOneWidget);

    // Extend rest timer (+15s) and Skip ('Bỏ qua')
    await tester.tap(find.text('+15s'));
    await tester.pump();
    await tester.tap(find.text('Bỏ qua'));
    await tester.pump();
    expect(find.textContaining('Nghỉ giữa hiệp:'), findsNothing);

    // Finish session -> returns result with new PR badge (14.5kg > 12kg)
    await tester.tap(find.text('Hoàn tất'));
    await tester.pumpAndSettle();

    expect(sessionResult, isNotNull);
    expect(sessionResult!.newPrBadges, isNotEmpty);
    expect(sessionResult!.newPrBadges.first, contains('PR tạ mới'));
  });

  testWidgets('GymAnalyticsSection renders 1RM LineChart and PR Trophy Board',
      (tester) async {
    final workouts = [
      WorkoutLog(
        id: 'w1',
        userId: 'u1',
        activityType: 'Gym',
        durationSeconds: 2400,
        caloriesBurned: 240,
        note: const WorkoutSessionMeta(
          mode: 'gym',
          rpe: 4,
          routineTitle: 'Home Dumbbell',
          exercises: [
            LoggedExerciseDetail(
              exerciseName: 'Đẩy ngực nằm sàn tạ đơn (DB Floor Press)',
              muscleGroup: 'Ngực',
              sets: [
                ExerciseSetEntry(
                  setNumber: 1,
                  reps: 10,
                  weightKg: 12,
                  completed: true,
                ),
              ],
            ),
          ],
        ).encode(),
        loggedAt: DateTime(2026, 12, 14, 18, 0),
      ),
      WorkoutLog(
        id: 'w2',
        userId: 'u1',
        activityType: 'Gym',
        durationSeconds: 2500,
        caloriesBurned: 260,
        note: const WorkoutSessionMeta(
          mode: 'gym',
          rpe: 4,
          routineTitle: 'Home Dumbbell',
          exercises: [
            LoggedExerciseDetail(
              exerciseName: 'Đẩy ngực nằm sàn tạ đơn (DB Floor Press)',
              muscleGroup: 'Ngực',
              sets: [
                ExerciseSetEntry(
                  setNumber: 1,
                  reps: 10,
                  weightKg: 15,
                  completed: true,
                ),
              ],
            ),
          ],
        ).encode(),
        loggedAt: DateTime(2026, 12, 16, 18, 0),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: GymAnalyticsSection(workouts: workouts),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('Kỷ lục cá nhân (PR · 1RM Epley)'), findsOneWidget);
    expect(find.text('Max 15.0 kg'), findsOneWidget);
  });
}
