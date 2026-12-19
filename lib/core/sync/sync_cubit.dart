import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:healthmate_vku/core/sync/offline_sync_engine.dart';

class SyncState extends Equatable {
  const SyncState({
    this.isSyncing = false,
    this.pendingCount = 0,
    this.lastReport,
  });

  final bool isSyncing;
  final int pendingCount;
  final SyncReport? lastReport;

  SyncState copyWith({
    bool? isSyncing,
    int? pendingCount,
    SyncReport? lastReport,
  }) {
    return SyncState(
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastReport: lastReport ?? this.lastReport,
    );
  }

  @override
  List<Object?> get props => [isSyncing, pendingCount, lastReport];
}

class SyncCubit extends Cubit<SyncState> {
  SyncCubit(this._engine) : super(const SyncState());

  final OfflineSyncEngine _engine;
  Timer? _autoSyncTimer;

  Future<void> init() async {
    await _engine.purgeGuestQueueItems();
    final pending = await _engine.getPendingCount();
    if (!isClosed) {
      emit(state.copyWith(pendingCount: pending));
    }
    _engine.startListening(
      onSynced: (report) {
        if (!isClosed) {
          emit(
            state.copyWith(
              isSyncing: false,
              pendingCount: report.remainingCount,
              lastReport: report,
            ),
          );
        }
      },
    );
  }

  Future<void> refreshPending({String? userId}) async {
    final pending = await _engine.getPendingCount(userId: userId);
    if (!isClosed) {
      emit(state.copyWith(pendingCount: pending));
    }
  }

  /// Called immediately after any local SQLite write/delete.
  /// Updates the pending badge right away and schedules a debounced
  /// background push so online writes reach Supabase automatically.
  void scheduleAutoSync() {
    unawaited(refreshPending());
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(milliseconds: 500), () {
      if (!isClosed) {
        unawaited(syncNow(pullRemote: false));
      }
    });
  }

  Future<SyncReport> syncNow({bool pullRemote = true}) async {
    _autoSyncTimer?.cancel();
    if (!isClosed) {
      emit(state.copyWith(isSyncing: true));
    }
    final report = await _engine.syncNow(pullRemote: pullRemote);
    if (!isClosed) {
      emit(
        state.copyWith(
          isSyncing: false,
          pendingCount: report.remainingCount,
          lastReport: report,
        ),
      );
    }
    return report;
  }

  @override
  Future<void> close() async {
    _autoSyncTimer?.cancel();
    await _engine.dispose();
    return super.close();
  }
}
