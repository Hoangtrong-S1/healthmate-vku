import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/dashboard_page.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/profile_page.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/pages/workout_page.dart';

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

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final userId = context.read<AuthCubit>().currentProfile?.id;
    if (userId != null) {
      context.read<HealthCubit>().loadDashboard(userId);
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
      const WorkoutPage(),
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
