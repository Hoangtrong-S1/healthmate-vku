import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/config/app_config.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';
import 'package:healthmate_vku/features/nutrition/presentation/cubit/nutrition_cubit.dart';

class SyncStatusCard extends StatelessWidget {
  const SyncStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthCubit>().currentProfile;
    final isGuest = profile?.id == kOfflineGuestUserId;

    return BlocBuilder<SyncCubit, SyncState>(
      builder: (context, state) {
        final report = state.lastReport;
        final sessionExpired =
            !isGuest && AppConfig.hasSupabaseCredentials && !state.hasCloudSession;
        final String subtitle;
        if (!AppConfig.hasSupabaseCredentials || isGuest) {
          subtitle = isGuest
              ? 'Chế độ Khách Offline · Dữ liệu chỉ lưu cục bộ trên thiết bị'
              : 'Chế độ Offline cục bộ · ${state.pendingCount} mục đang chờ trong SQLite';
        } else if (sessionExpired) {
          subtitle =
              'Phiên đăng nhập Cloud đã hết hạn · Hãy đăng xuất rồi đăng nhập lại để bật đồng bộ & AI Vision (${state.pendingCount} mục đang chờ)';
        } else if (report != null && report.failedCount > 0) {
          subtitle =
              'Lỗi đồng bộ ${report.failedCount} mục · Còn ${state.pendingCount} mục chờ thử lại';
        } else if (report != null &&
            (report.pushedCount > 0 || report.pulledCount > 0)) {
          final parts = <String>[];
          if (report.pushedCount > 0) parts.add('đẩy ${report.pushedCount}');
          if (report.pulledCount > 0) parts.add('tải ${report.pulledCount}');
          subtitle =
              'Đã đồng bộ (${parts.join(', ')}) · Còn ${state.pendingCount} chờ đẩy';
        } else if (state.pendingCount == 0) {
          subtitle = 'Đã đồng bộ đầy đủ với Supabase Cloud';
        } else {
          subtitle =
              'Hàng đợi chờ đồng bộ lên Supabase: ${state.pendingCount} mục';
        }

        final hasPendingOrError = !isGuest &&
            (sessionExpired ||
                state.pendingCount > 0 ||
                (report?.failedCount ?? 0) > 0);

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  isGuest
                      ? Icons.cloud_off_outlined
                      : hasPendingOrError
                          ? Icons.cloud_upload_outlined
                          : Icons.cloud_done_outlined,
                  color: isGuest
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : hasPendingOrError
                          ? AppColors.warning
                          : AppColors.success,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Offline Sync Engine',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (!isGuest)
                  state.isSyncing
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          onPressed: () async {
                            final healthCubit = context.read<HealthCubit>();
                            NutritionCubit? nutritionCubit;
                            try {
                              nutritionCubit = context.read<NutritionCubit>();
                            } catch (_) {}
                            final currentProfile =
                                context.read<AuthCubit>().currentProfile;
                            await context
                                .read<SyncCubit>()
                                .syncNow(pullRemote: true);
                            if (currentProfile != null) {
                              await healthCubit
                                  .loadDashboard(currentProfile.id);
                              await nutritionCubit?.loadForDate(
                                userId: currentProfile.id,
                                profile: currentProfile,
                              );
                            }
                          },
                          child: const Text('Đồng bộ'),
                        ),
              ],
            ),
          ),
        );
      },
    );
  }
}
