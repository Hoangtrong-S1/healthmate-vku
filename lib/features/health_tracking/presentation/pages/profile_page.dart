import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/config/app_config.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/core/theme/theme_cubit.dart';
import 'package:healthmate_vku/features/auth/domain/entities/user_profile.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_state.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/water_cup_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/widgets/health_report_sheet.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, this.syncSection});

  final Widget? syncSection;

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthCubit>().currentProfile;
    if (profile == null) return const SizedBox.shrink();
    final themeMode = context.watch<ThemeCubit>().state;

    return BlocBuilder<HealthCubit, HealthState>(
      builder: (context, healthState) {
        final pending = healthState.summary?.pendingSyncCount ?? 0;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                      child: Text(
                        profile.fullName.isNotEmpty
                            ? profile.fullName[0].toUpperCase()
                            : 'H',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.fullName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            profile.email,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${profile.heightCm.round()} cm · ${profile.weightKg.toStringAsFixed(1)} kg · BMI ${profile.bmi.toStringAsFixed(1)}',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('Mục tiêu hằng ngày'),
                    subtitle: Text(
                      '${profile.dailyWaterGoalMl} ml nước · ${profile.dailyCalorieGoal} kcal · ${profile.dailySleepGoalHours}h ngủ',
                    ),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _showGoalsDialog(context, profile),
                  ),
                  const Divider(height: 1),
                  const _WaterCupTile(),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.dark_mode_outlined),
                    title: const Text('Giao diện tối (Dark Mode)'),
                    value: themeMode == ThemeMode.dark,
                    onChanged: (isDark) => context
                        .read<ThemeCubit>()
                        .setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (syncSection != null)
              syncSection!
            else
              Card(
                child: ListTile(
                  leading: Icon(
                    pending > 0
                        ? Icons.cloud_upload_outlined
                        : Icons.cloud_done_outlined,
                    color: pending > 0 ? AppColors.warning : AppColors.success,
                  ),
                  title: const Text('Đồng bộ Offline-First (SQLite ↔ Supabase)'),
                  subtitle: Text(
                    AppConfig.hasSupabaseCredentials
                        ? 'Hàng đợi chờ đồng bộ: $pending bản ghi'
                        : 'Chế độ cục bộ · Hàng đợi lưu sẵn: $pending bản ghi',
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                key: const ValueKey('export-report-tile'),
                leading: const Icon(Icons.ios_share_rounded),
                title: const Text('Xem / Sao chép báo cáo sức khỏe 7 ngày'),
                subtitle: const Text(
                  'JSON · CSV · Văn bản — sao lưu hoặc gửi tư vấn',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _openWeeklyReport(context, profile),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () => context.read<AuthCubit>().signOut(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Đăng xuất'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openWeeklyReport(
    BuildContext context,
    UserProfile profile,
  ) async {
    final report = await context.read<HealthCubit>().buildWeeklyReport(profile);
    if (!context.mounted) return;
    await HealthReportSheet.show(context, report);
  }

  Future<void> _showGoalsDialog(
    BuildContext context,
    UserProfile profile,
  ) async {
    final waterCtrl =
        TextEditingController(text: profile.dailyWaterGoalMl.toString());
    final calCtrl =
        TextEditingController(text: profile.dailyCalorieGoal.toString());
    final sleepCtrl =
        TextEditingController(text: profile.dailySleepGoalHours.toString());
    final authCubit = context.read<AuthCubit>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chỉnh mục tiêu hằng ngày'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: waterCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Nước uống (ml)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: calCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Calo (kcal)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: sleepCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Giấc ngủ (giờ)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final water =
                  int.tryParse(waterCtrl.text.trim()) ?? profile.dailyWaterGoalMl;
              final cal =
                  int.tryParse(calCtrl.text.trim()) ?? profile.dailyCalorieGoal;
              final sleep = double.tryParse(sleepCtrl.text.trim()) ??
                  profile.dailySleepGoalHours;
              Navigator.pop(ctx);
              authCubit.saveProfile(
                profile.copyWith(
                  dailyWaterGoalMl: water.clamp(500, 8000),
                  dailyCalorieGoal: cal.clamp(800, 6000),
                  dailySleepGoalHours: sleep.clamp(3.0, 14.0),
                ),
              );
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      waterCtrl.dispose();
      calCtrl.dispose();
      sleepCtrl.dispose();
    });
  }
}

/// Chọn mức cốc nước mặc định (200 / 250 / 350 ml) cho nút thêm nhanh.
class _WaterCupTile extends StatelessWidget {
  const _WaterCupTile();

  @override
  Widget build(BuildContext context) {
    final cupMl = context.watch<WaterCupCubit>().state;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_drink_outlined,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Mức cốc nước mặc định',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              key: const ValueKey('water-cup-selector'),
              showSelectedIcon: false,
              segments: [
                for (final ml in WaterCupCubit.options)
                  ButtonSegment<int>(value: ml, label: Text('$ml ml')),
              ],
              selected: {cupMl},
              onSelectionChanged: (selection) =>
                  context.read<WaterCupCubit>().setCupSize(selection.first),
            ),
          ),
        ],
      ),
    );
  }
}
