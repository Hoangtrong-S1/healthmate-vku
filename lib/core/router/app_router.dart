import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_state.dart';
import 'package:healthmate_vku/features/auth/presentation/pages/login_page.dart';
import 'package:healthmate_vku/features/auth/presentation/pages/onboarding_page.dart';

class AppRoutes {
  const AppRoutes._();

  static const String login = '/login';
  static const String onboarding = '/onboarding';
  static const String home = '/';
}

class _CubitRefreshListenable extends ChangeNotifier {
  _CubitRefreshListenable(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter({
  required AuthCubit authCubit,
  required Widget Function() homeBuilder,
}) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.home,
    refreshListenable: _CubitRefreshListenable(authCubit.stream),
    redirect: (context, state) {
      final authState = authCubit.state;
      final loc = state.matchedLocation;

      if (authState is AuthInitial || authState is AuthLoading) {
        return null;
      }
      if (authState is AuthUnauthenticated) {
        return loc == AppRoutes.login ? null : AppRoutes.login;
      }
      if (authState is AuthNeedsOnboarding) {
        return loc == AppRoutes.onboarding ? null : AppRoutes.onboarding;
      }
      if (authState is AuthAuthenticated &&
          (loc == AppRoutes.login || loc == AppRoutes.onboarding)) {
        return AppRoutes.home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) {
          final profile = authCubit.currentProfile;
          if (profile == null) return const LoginPage();
          return OnboardingPage(profile: profile);
        },
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => homeBuilder(),
      ),
    ],
  );
}
