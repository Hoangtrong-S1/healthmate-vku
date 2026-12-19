import 'package:get_it/get_it.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/data/repositories/ai_coach_repository_impl.dart';
import 'package:healthmate_vku/features/ai_coach/domain/repositories/ai_coach_repository.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:healthmate_vku/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:healthmate_vku/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:healthmate_vku/features/auth/domain/repositories/auth_repository.dart';
import 'package:healthmate_vku/features/auth/domain/usecases/auth_usecases.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/data/datasources/health_local_datasource.dart';
import 'package:healthmate_vku/features/health_tracking/data/repositories/health_repository_impl.dart';
import 'package:healthmate_vku/features/health_tracking/domain/repositories/health_repository.dart';
import 'package:healthmate_vku/features/health_tracking/domain/usecases/health_usecases.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/ai_food_photo_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/mlkit_food_scanner_service.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/nutrition_local_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/datasources/open_food_facts_datasource.dart';
import 'package:healthmate_vku/features/nutrition/data/repositories/nutrition_repository_impl.dart';
import 'package:healthmate_vku/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

final GetIt sl = GetIt.instance;

Future<void> initDependencies({
  AppDatabase? databaseOverride,
  SharedPreferences? prefsOverride,
  ConnectivityService? connectivityOverride,
  SupabaseClient? supabaseOverride,
}) async {
  await sl.reset();

  final prefs = prefsOverride ?? await SharedPreferences.getInstance();
  final db = databaseOverride ?? await AppDatabase.open();
  final connectivity = connectivityOverride ?? DeviceConnectivityService();

  sl
    ..registerSingleton<SharedPreferences>(prefs)
    ..registerSingleton<AppDatabase>(db)
    ..registerSingleton<ConnectivityService>(connectivity)
    ..registerLazySingleton<Uuid>(() => const Uuid())
    ..registerFactory<ThemeCubit>(() => ThemeCubit(sl<SharedPreferences>()));

  if (supabaseOverride != null) {
    sl.registerSingleton<SupabaseClient>(supabaseOverride);
  }

  final supabase = sl.isRegistered<SupabaseClient>() ? sl<SupabaseClient>() : null;

  // Core: Offline Sync Engine
  sl
    ..registerLazySingleton<SyncTransport>(() => SupabaseSyncTransport(supabase))
    ..registerLazySingleton<OfflineSyncEngine>(
      () => OfflineSyncEngine(
        database: sl<AppDatabase>(),
        connectivity: sl<ConnectivityService>(),
        transport: sl<SyncTransport>(),
      ),
    )
    ..registerLazySingleton<SyncCubit>(
      () => SyncCubit(sl<OfflineSyncEngine>()),
    );

  // Feature: Auth & Onboarding
  sl
    ..registerLazySingleton<AuthLocalDataSource>(
      () => AuthLocalDataSourceImpl(
        database: sl<AppDatabase>(),
        prefs: sl<SharedPreferences>(),
      ),
    )
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSourceImpl(supabase),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        localDataSource: sl<AuthLocalDataSource>(),
        remoteDataSource: sl<AuthRemoteDataSource>(),
        onMutationQueued: () => sl<SyncCubit>().scheduleAutoSync(),
      ),
    )
    ..registerLazySingleton(() => GetCurrentProfileUseCase(sl<AuthRepository>()))
    ..registerLazySingleton(() => SignInUseCase(sl<AuthRepository>()))
    ..registerLazySingleton(() => SignUpUseCase(sl<AuthRepository>()))
    ..registerLazySingleton(() => ContinueGuestUseCase(sl<AuthRepository>()))
    ..registerLazySingleton(() => UpdateProfileUseCase(sl<AuthRepository>()))
    ..registerLazySingleton(() => SignOutUseCase(sl<AuthRepository>()))
    ..registerLazySingleton<AuthCubit>(
      () => AuthCubit(
        getCurrentProfile: sl<GetCurrentProfileUseCase>(),
        signIn: sl<SignInUseCase>(),
        signUp: sl<SignUpUseCase>(),
        continueGuest: sl<ContinueGuestUseCase>(),
        updateProfile: sl<UpdateProfileUseCase>(),
        signOut: sl<SignOutUseCase>(),
        onSessionChanged: (uid) =>
            sl<SyncCubit>().resetForSessionChange(userId: uid),
      ),
    );

  // Feature: Health Tracking & Dashboard
  sl
    ..registerLazySingleton<HealthLocalDataSource>(
      () => HealthLocalDataSource(
        sl<AppDatabase>(),
        onMutationQueued: () => sl<SyncCubit>().scheduleAutoSync(),
      ),
    )
    ..registerLazySingleton<HealthRepository>(
      () => HealthRepositoryImpl(
        localDataSource: sl<HealthLocalDataSource>(),
        uuid: sl<Uuid>(),
      ),
    )
    ..registerLazySingleton(
      () => GetDailyHealthSummaryUseCase(sl<HealthRepository>()),
    )
    ..registerLazySingleton(() => AddWaterLogUseCase(sl<HealthRepository>()))
    ..registerLazySingleton(() => AddSleepLogUseCase(sl<HealthRepository>()))
    ..registerLazySingleton(() => AddWeightLogUseCase(sl<HealthRepository>()))
    ..registerLazySingleton(() => AddWorkoutLogUseCase(sl<HealthRepository>()))
    ..registerFactory<HealthCubit>(
      () => HealthCubit(
        repository: sl<HealthRepository>(),
        getDailySummary: sl<GetDailyHealthSummaryUseCase>(),
        addWaterLog: sl<AddWaterLogUseCase>(),
        addSleepLog: sl<AddSleepLogUseCase>(),
        addWeightLog: sl<AddWeightLogUseCase>(),
        addWorkoutLog: sl<AddWorkoutLogUseCase>(),
      ),
    )
    ..registerFactory<WaterCupCubit>(
      () => WaterCupCubit(sl<SharedPreferences>()),
    );

  // Feature: Nutrition & On-Device ML Kit Scanner
  sl
    ..registerLazySingleton<NutritionLocalDataSource>(
      () => NutritionLocalDataSource(
        sl<AppDatabase>(),
        onMutationQueued: () => sl<SyncCubit>().scheduleAutoSync(),
      ),
    )
    ..registerLazySingleton<OpenFoodFactsDataSource>(
      () => OpenFoodFactsDataSource(),
    )
    ..registerLazySingleton<MlKitFoodScannerService>(
      () => MlKitFoodScannerService(),
    )
    ..registerLazySingleton<AiFoodPhotoService>(
      () => AiFoodPhotoService(
        connectivity: sl<ConnectivityService>(),
        supabaseClient: supabase,
      ),
    )
    ..registerLazySingleton<NutritionRepository>(
      () => NutritionRepositoryImpl(
        localDataSource: sl<NutritionLocalDataSource>(),
        openFoodFacts: sl<OpenFoodFactsDataSource>(),
        uuid: sl<Uuid>(),
      ),
    )
    ..registerFactory<NutritionCubit>(
      () => NutritionCubit(
        repository: sl<NutritionRepository>(),
        scanner: sl<MlKitFoodScannerService>(),
        photoAnalyzer: sl<AiFoodPhotoService>(),
        prefs: sl<SharedPreferences>(),
      ),
    );

  // Feature: AI Health Coach (Gemini Edge Function + On-Device Fallback)
  sl
    ..registerLazySingleton<AiCoachRepository>(
      () => AiCoachRepositoryImpl(
        connectivity: sl<ConnectivityService>(),
        uuid: sl<Uuid>(),
        supabaseClient: supabase,
      ),
    )
    ..registerFactory<AiCoachCubit>(
      () => AiCoachCubit(
        repository: sl<AiCoachRepository>(),
        uuid: sl<Uuid>(),
        prefs: sl<SharedPreferences>(),
        photoAnalyzer: sl<AiFoodPhotoService>(),
      ),
    );
}
