import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/entities/health_logs.dart';
import 'package:healthmate_vku/features/health_tracking/domain/services/health_report_exporter.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

UserProfile _profile() => UserProfile(
      id: 'u1',
      email: 'tung@vku.udn.vn',
      fullName: 'Tùng VKU',
      heightCm: 170,
      weightKg: 65,
      targetWeightKg: 62,
      dailyWaterGoalMl: 2000,
      dailyCalorieGoal: 1800,
      dailySleepGoalHours: 7,
      onboardingCompleted: true,
      updatedAt: DateTime(2026, 12, 16),
    );

DailyHealthSummary _day(
  int day, {
  int water = 0,
  double sleep = 0,
  int kcal = 0,
  int workoutMin = 0,
  int burned = 0,
  double? weight,
}) =>
    DailyHealthSummary(
      date: DateTime(2026, 12, day),
      waterMl: water,
      sleepHours: sleep,
      caloriesIntake: kcal,
      workoutMinutes: workoutMin,
      caloriesBurned: burned,
      latestWeightKg: weight,
      pendingSyncCount: 0,
    );

WeeklyHealthReport _sampleReport() => WeeklyHealthReport(
      profile: _profile(),
      generatedAt: DateTime(2026, 12, 16, 20, 30),
      days: [
        _day(10, water: 2000, sleep: 7.5, kcal: 1700),
        _day(11, water: 1500, sleep: 6, kcal: 1900, workoutMin: 30, burned: 250),
        _day(12, water: 2500, sleep: 8, kcal: 1800),
        _day(13),
        _day(14, water: 2100, sleep: 7, kcal: 2000, workoutMin: 45, burned: 400),
        _day(15, water: 1000, sleep: 5.5, kcal: 1600),
        _day(16, water: 2000, sleep: 7.2, kcal: 1500, weight: 64.2),
      ],
    );

void main() {
  group('HealthReportExporter', () {
    test('summary statistics are computed over 7 days', () {
      final r = _sampleReport();
      expect(r.totalWaterMl, 11100);
      expect(r.avgWaterMl.round(), 1586);
      expect(r.daysWaterGoalMet, 4);
      expect(r.daysSleepGoalMet, 4);
      expect(r.totalWorkoutMinutes, 75);
      expect(r.totalCaloriesBurned, 650);
      expect(r.latestWeightKg, 64.2);
    });

    test('JSON export is valid and contains profile, goals & daily rows', () {
      final json = jsonDecode(HealthReportExporter.toJson(_sampleReport()))
          as Map<String, dynamic>;

      expect(json['app'], 'HealthMate VKU');
      expect(json['period'], {'from': '2026-12-10', 'to': '2026-12-16', 'days': 7});
      expect(json['profile']['full_name'], 'Tùng VKU');
      expect(json['profile']['weight_kg'], 64.2);
      expect(json['profile']['bmi'], 22.2);
      expect(json['goals']['water_ml'], 2000);
      expect(json['summary']['days_water_goal_met'], 4);
      final daily = json['daily'] as List;
      expect(daily, hasLength(7));
      expect(daily.last['date'], '2026-12-16');
      expect(daily[1]['workout_minutes'], 30);
    });

    test('CSV export has header + one row per day', () {
      final lines = HealthReportExporter.toCsv(_sampleReport()).split('\n');
      expect(lines.first, HealthReportExporter.csvHeader);
      expect(lines, hasLength(8));
      expect(lines[2], '2026-12-11,1500,6.0,1900,30,250');
      expect(lines[4], '2026-12-13,0,0.0,0,0,0');
    });

    test('Text export is human-readable Vietnamese', () {
      final text = HealthReportExporter.toText(_sampleReport());
      expect(text, startsWith('BÁO CÁO SỨC KHỎE 7 NGÀY — HealthMate VKU'));
      expect(text, contains('Giai đoạn: 10/12 → 16/12'));
      expect(text, contains('đạt mục tiêu 2000 ml: 4/7 ngày'));
      expect(text, contains('16/12: 2000 ml nước · 7.2h ngủ · 1500 kcal · 0 phút tập'));
    });

    test('export() dispatches by format', () {
      final r = _sampleReport();
      expect(
        HealthReportExporter.export(r, HealthReportFormat.csv),
        HealthReportExporter.toCsv(r),
      );
      expect(HealthReportFormat.text.label, 'Văn bản');
    });
  });

  group('HealthCubit.buildWeeklyReport + Profile export UI', () {
    sqfliteFfiInit();

    late AppDatabase db;
    late AuthCubit authCubit;
    late HealthCubit healthCubit;
    late ThemeCubit themeCubit;
    late WaterCupCubit waterCupCubit;
    late HealthRepositoryImpl healthRepo;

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
      healthRepo = HealthRepositoryImpl(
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
      themeCubit = ThemeCubit(prefs);
      waterCupCubit = WaterCupCubit(prefs);

      await authCubit.continueOfflineGuest(fullName: 'Tùng VKU');
      await authCubit.saveProfile(
        authCubit.currentProfile!.copyWith(onboardingCompleted: true),
      );
    });

    tearDown(() async {
      await authCubit.close();
      await healthCubit.close();
      await themeCubit.close();
      await waterCupCubit.close();
      await db.close();
    });

    test('aggregates the last 7 days from SQLite', () async {
      final profile = authCubit.currentProfile!;
      final now = DateTime.now();
      await healthRepo.addWaterLog(
        userId: profile.id,
        amountMl: 600,
        loggedAt: DateTime(now.year, now.month, now.day - 2, 9),
      );
      await healthRepo.addWaterLog(userId: profile.id, amountMl: 250);
      await healthRepo.addWaterLog(
        userId: profile.id,
        amountMl: 999,
        loggedAt: DateTime(now.year, now.month, now.day - 10, 9),
      );

      final report = await healthCubit.buildWeeklyReport(profile);
      expect(report.days, hasLength(7));
      expect(report.days.last.waterMl, 250);
      expect(report.days[4].waterMl, 600);
      expect(report.totalWaterMl, 850); // log 10 ngày trước bị loại
    });

    testWidgets('Profile export tile opens report and copies CSV to clipboard',
        (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: authCubit),
            BlocProvider.value(value: healthCubit),
            BlocProvider.value(value: themeCubit),
            BlocProvider.value(value: waterCupCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: ProfilePage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tile = find.byKey(const ValueKey('export-report-tile'));
      await tester.scrollUntilVisible(tile, 200);
      await tester.runAsync(() async {
        await tester.tap(tile);
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await tester.pumpAndSettle();

      expect(find.text('Báo cáo sức khỏe 7 ngày'), findsOneWidget);
      expect(
        find.textContaining('BÁO CÁO SỨC KHỎE 7 NGÀY'),
        findsOneWidget,
      );

      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();
      expect(find.textContaining(HealthReportExporter.csvHeader), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('report-copy-button')));
      await tester.pumpAndSettle();
      expect(copied, startsWith(HealthReportExporter.csvHeader));
      expect(copied!.split('\n'), hasLength(8));
      expect(find.textContaining('Đã sao chép báo cáo (CSV)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
