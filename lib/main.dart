import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:healthmate_vku/core/camera/windows_camera_delegate.dart';
import 'package:healthmate_vku/core/config/app_config.dart';
import 'package:healthmate_vku/core/di/service_locator.dart';
import 'package:healthmate_vku/core/router/app_router.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/core/sync/sync_status_card.dart';
import 'package:healthmate_vku/core/theme/app_theme.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/cubit/ai_coach_cubit.dart';
import 'package:healthmate_vku/features/ai_coach/presentation/pages/ai_coach_page.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/app_shell_page.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/pages/nutrition_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerWindowsCameraDelegate();
  await AppConfig.load();

  SupabaseClient? supabaseClient;
  if (AppConfig.hasSupabaseCredentials) {
    final supabase = await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
    supabaseClient = supabase.client;
  }

  await initDependencies(supabaseOverride: supabaseClient);

  runApp(const HealthMateApp());
}

class HealthMateApp extends StatefulWidget {
  const HealthMateApp({super.key});

  @override
  State<HealthMateApp> createState() => _HealthMateAppState();
}

class _HealthMateAppState extends State<HealthMateApp> {
  late final AuthCubit _authCubit;
  late final SyncCubit _syncCubit;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authCubit = sl<AuthCubit>()..checkSession();
    _syncCubit = sl<SyncCubit>()..init();
    _router = createAppRouter(
      authCubit: _authCubit,
      homeBuilder: () => const AppShellPage(
        nutritionTab: NutritionPage(),
        aiCoachTab: AiCoachPage(),
        syncSection: SyncStatusCard(),
      ),
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(create: (_) => sl<ThemeCubit>()),
        BlocProvider<AuthCubit>.value(value: _authCubit),
        BlocProvider<SyncCubit>.value(value: _syncCubit),
        BlocProvider<HealthCubit>(create: (_) => sl<HealthCubit>()),
        BlocProvider<WaterCupCubit>(create: (_) => sl<WaterCupCubit>()),
        BlocProvider<NutritionCubit>(create: (_) => sl<NutritionCubit>()),
        BlocProvider<AiCoachCubit>(create: (_) => sl<AiCoachCubit>()),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) {
          return MaterialApp.router(
            title: 'HealthMate VKU',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
