import 'package:get_it/get_it.dart';
import 'package:healthmate_vku/core/database/app_database.dart';
import 'package:healthmate_vku/core/network/connectivity_service.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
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
}
