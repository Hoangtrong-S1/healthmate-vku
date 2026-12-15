import 'package:get_it/get_it.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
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

  // Feature: Auth & Onboarding
  sl
    ..registerLazySingleton<AuthLocalDataSource>(
      () => AuthLocalDataSourceImpl(
        database: sl<AppDatabase>(),
        prefs: sl<SharedPreferences>(),
      ),
    )
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSourceImpl(
        sl.isRegistered<SupabaseClient>() ? sl<SupabaseClient>() : null,
      ),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        localDataSource: sl<AuthLocalDataSource>(),
        remoteDataSource: sl<AuthRemoteDataSource>(),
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
      ),
    );

  // Feature: Health Tracking & Dashboard
  sl
    ..registerLazySingleton<HealthLocalDataSource>(
      () => HealthLocalDataSource(sl<AppDatabase>()),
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
    );
}
