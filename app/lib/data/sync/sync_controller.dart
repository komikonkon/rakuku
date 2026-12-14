import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/env.dart';
import '../local/database_provider.dart';
import '../remote/sync_remote.dart';
import 'sync_service.dart';

/// サーバ。Supabase 未設定（UI 確認モード）なら null で、同期はしない。
final syncRemoteProvider = Provider<SyncRemote?>((ref) {
  if (!Env.isSupabaseConfigured) return null;
  return SupabaseSyncRemote(Supabase.instance.client);
});

final syncServiceProvider = Provider<SyncService?>((ref) {
  final remote = ref.watch(syncRemoteProvider);
  if (remote == null) return null;
  return SyncService(ref.watch(appDatabaseProvider), remote);
});

enum SyncPhase {
  /// Supabase 未設定。同期しない。
  disabled,
  idle,
  syncing,

  /// 直近の同期に失敗（オフライン等）。未送信分は端末に残っている。
  failed,
}

@immutable
class SyncState {
  const SyncState(this.phase, {this.lastSyncedAt});

  final SyncPhase phase;

  /// 最後に同期に成功した時刻（端末時刻）。
  final DateTime? lastSyncedAt;
}

/// 同期の実行窓口。画面や保存処理は [sync] を呼ぶだけでよい。
///
/// 同時に1本だけ走らせる。実行中に呼ばれたら、終わった後にもう1回だけ走らせる
/// （実行中に保存された変更も送るため）。
final syncControllerProvider =
    NotifierProvider<SyncController, SyncState>(SyncController.new);

class SyncController extends Notifier<SyncState> {
  Future<void>? _running;
  bool _again = false;

  @override
  SyncState build() => ref.watch(syncServiceProvider) == null
      ? const SyncState(SyncPhase.disabled)
      : const SyncState(SyncPhase.idle);

  /// 同期する。失敗しても例外は投げず、状態を [SyncPhase.failed] にする。
  Future<void> sync() {
    final service = ref.read(syncServiceProvider);
    if (service == null) return Future.value();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final future = _run(service).whenComplete(() => _running = null);
    _running = future;
    return future;
  }

  Future<void> _run(SyncService service) async {
    do {
      _again = false;
      _set(SyncState(SyncPhase.syncing, lastSyncedAt: state.lastSyncedAt));
      try {
        final report = await service.sync();
        debugPrint('sync: $report');
        _set(SyncState(SyncPhase.idle, lastSyncedAt: DateTime.now()));
      } catch (e) {
        debugPrint('sync failed: $e');
        _set(SyncState(SyncPhase.failed, lastSyncedAt: state.lastSyncedAt));
        return; // 失敗時は再実行しない（次のきっかけで再試行）
      }
    } while (_again && ref.mounted);
  }

  void _set(SyncState next) {
    if (ref.mounted) state = next;
  }
}
