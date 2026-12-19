import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/dashboard_page.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/profile_page.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';
import 'package:healthmate_vku/features/workout/presentation/pages/workout_hub_page.dart';

class AppShellPage extends StatefulWidget {
  const AppShellPage({
    super.key,
    this.nutritionTab,
    this.aiCoachTab,
    this.syncSection,
  });

  final Widget? nutritionTab;
  final Widget? aiCoachTab;
  final Widget? syncSection;

  /// Allows descendant tab pages (e.g. AI Coach action buttons) to switch tabs.
  static void jumpToTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_AppShellPageState>();
    state?.setTab(index);
  }

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage> {
  int _index = 0;

  void setTab(int index) {
    if (index < 0 || index >= _titles.length) return;
    setState(() => _index = index);
  }

  @override
  void initState() {
    super.initState();
    final profile = context.read<AuthCubit>().currentProfile;
    if (profile != null) {
      context.read<HealthCubit>().loadDashboard(profile.id);
      if (profile.id != kOfflineGuestUserId) {
        unawaited(_syncAndRefresh(profile.id));
      }
    }
  }

  Future<void> _syncAndRefresh(String userId) async {
    SyncCubit? syncCubit;
    HealthCubit? healthCubit;
    NutritionCubit? nutritionCubit;
    AuthCubit? authCubit;
    try {
      syncCubit = context.read<SyncCubit>();
    } catch (_) {}
    try {
      healthCubit = context.read<HealthCubit>();
    } catch (_) {}
    try {
      nutritionCubit = context.read<NutritionCubit>();
    } catch (_) {}
    try {
      authCubit = context.read<AuthCubit>();
    } catch (_) {}

    if (syncCubit == null) return;
    final report = await syncCubit.syncNow(pullRemote: true);
    if (!mounted) return;
    if (report.pulledCount > 0 || report.pushedCount > 0) {
      await healthCubit?.loadDashboard(userId);
      await nutritionCubit?.loadForDate(
        userId: userId,
        profile: authCubit?.currentProfile,
      );
    }
  }

  static const _titles = [
    'HealthMate',
    'Dinh dưỡng & ML Kit',
    'Tập luyện',
    'AI Coach',
    'Hồ sơ & Cài đặt',
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(onJumpToTab: (i) => setState(() => _index = i)),
      widget.nutritionTab ??
          const Center(child: Text('Module Dinh dưỡng & ML Kit (Khối 4)')),
      const WorkoutHubPage(),
      widget.aiCoachTab ??
          const Center(child: Text('Module AI Coach (Khối 4)')),
      ProfilePage(syncSection: widget.syncSection),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Hôm nay',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant_rounded),
            label: 'Ăn uống',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center_rounded),
            label: 'Tập luyện',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome_rounded),
            label: 'AI Coach',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Hồ sơ',
          ),
        ],
      ),
    );
  }
}
