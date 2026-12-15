import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/config/app_config.dart';
import 'package:healthmate_vku/core/sync/sync_cubit.dart';
import 'package:healthmate_vku/core/theme/app_colors.dart';
import 'package:healthmate_vku/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:healthmate_vku/features/health_tracking/presentation/cubit/health_cubit.dart';

class SyncStatusCard extends StatelessWidget {
  const SyncStatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SyncCubit, SyncState>(
      builder: (context, state) {
        final report = state.lastReport;
        final subtitle = !AppConfig.hasSupabaseCredentials
            ? 'Chế độ Offline cục bộ · ${state.pendingCount} mục đang chờ trong hàng đợi SQLite'
            : report != null && report.pushedCount > 0
                ? 'Vừa đồng bộ ${report.pushedCount} mục · Còn ${state.pendingCount} chờ đẩy'
                : 'Hàng đợi chờ đồng bộ lên Supabase: ${state.pendingCount} mục';

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  state.pendingCount > 0
                      ? Icons.cloud_upload_outlined
                      : Icons.cloud_done_outlined,
                  color: state.pendingCount > 0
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
                state.isSyncing
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : TextButton(
                        onPressed: () async {
                          final healthCubit = context.read<HealthCubit>();
                          final userId =
                              context.read<AuthCubit>().currentProfile?.id;
                          await context.read<SyncCubit>().syncNow();
                          if (userId != null) {
                            await healthCubit.loadDashboard(userId);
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
