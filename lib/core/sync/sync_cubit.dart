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

  Future<void> init() async {
    final pending = await _engine.getPendingCount();
    emit(state.copyWith(pendingCount: pending));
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

  Future<void> refreshPending() async {
    final pending = await _engine.getPendingCount();
    emit(state.copyWith(pendingCount: pending));
  }

  Future<void> syncNow() async {
    emit(state.copyWith(isSyncing: true));
    final report = await _engine.syncNow();
    emit(
      state.copyWith(
        isSyncing: false,
        pendingCount: report.remainingCount,
        lastReport: report,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _engine.dispose();
    return super.close();
  }
}
