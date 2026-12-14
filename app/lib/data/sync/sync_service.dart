import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../local/app_database.dart';
import '../remote/sync_remote.dart';
import 'wire.dart';

/// 1回の同期の結果（件数）。
class SyncReport {
  const SyncReport({required this.pushed, required this.pulled});

  final int pushed;
  final int pulled;

  @override
  String toString() => 'SyncReport(pushed: $pushed, pulled: $pulled)';
}

enum _Applied { applied, keptLocal, missingParent }

/// 端末の Drift と Supabase の同期（設計: docs/design/sync.md）。
///
/// - push: `is_dirty` の行を親 → 子の順に upsert し、サーバ時刻の updated_at を反映して
///   `is_dirty` を下ろす。送信中に端末で更新された行は未 push のまま残す。
/// - pull: テーブルごとにカーソル（前回取り込んだ updated_at の最大値）から少し戻して
///   差分を取り、LWW で取り込む。端末の未 push の変更の方が新しければ端末側を残す。
class SyncService {
  SyncService(
    this._db,
    this._remote, {
    this.batchSize = 500,
    this.pullOverlap = const Duration(seconds: 5),
  });

  final AppDatabase _db;
  final SyncRemote _remote;

  /// 1回の upsert / 取得の最大件数。
  final int batchSize;

  /// pull 時にカーソルから戻す幅。同時刻付近にコミットされた行の取りこぼし対策。
  final Duration pullOverlap;

  /// 送信中に端末で更新された行の ID → 送った版のサーバ updated_at。
  /// 直後の pull で「自分が送った古い版」が返ってきても、端末の新しい変更を
  /// 上書きしないために使う（端末とサーバの時計のずれに左右されない）。
  final Map<String, DateTime> _editedDuringPush = {};

  /// サインインを確かめてから push → pull する。失敗したら例外（未送信分は残る）。
  Future<SyncReport> sync() async {
    _editedDuringPush.clear();
    final userId = await _remote.ensureSignedIn();
    final pushed = await pushPending(userId);
    final pulled = await pullChanges();
    return SyncReport(pushed: pushed, pulled: pulled);
  }

  // ===================== push =====================

  /// 未 push の行を送る（collections → items → review_states。FK のため親が先）。
  /// user_id が未設定の行には [userId] を入れる。別ユーザーの行は送らない。
  Future<int> pushPending(String userId) async {
    final db = _db;
    var count = 0;

    count += await _push<CollectionRow>(
      table: 'collections',
      idColumn: 'collection_id',
      load: () => (db.select(db.collections)
            ..where(
              (t) =>
                  t.isDirty.equals(true) &
                  (t.userId.isNull() | t.userId.equals(userId)),
            ))
          .get(),
      idOf: (r) => r.collectionId,
      updatedAtOf: (r) => r.updatedAt,
      toWire: (r) => collectionToWire(r, userId),
      markClean: (id, sentAt, serverAt) => (db.update(db.collections)
            ..where(
              (t) => t.collectionId.equals(id) & t.updatedAt.equals(sentAt),
            ))
          .write(
        CollectionsCompanion(
          userId: Value(userId),
          updatedAt: Value(serverAt),
          isDirty: const Value(false),
        ),
      ),
    );

    count += await _push<ItemRow>(
      table: 'items',
      idColumn: 'item_id',
      load: () => (db.select(db.items)
            ..where(
              (t) =>
                  t.isDirty.equals(true) &
                  (t.userId.isNull() | t.userId.equals(userId)),
            ))
          .get(),
      idOf: (r) => r.itemId,
      updatedAtOf: (r) => r.updatedAt,
      toWire: (r) => itemToWire(r, userId),
      markClean: (id, sentAt, serverAt) => (db.update(db.items)
            ..where((t) => t.itemId.equals(id) & t.updatedAt.equals(sentAt)))
          .write(
        ItemsCompanion(
          userId: Value(userId),
          updatedAt: Value(serverAt),
          isDirty: const Value(false),
        ),
      ),
    );

    count += await _push<ReviewStateRow>(
      table: 'review_states',
      idColumn: 'review_state_id',
      load: () => (db.select(db.reviewStates)
            ..where(
              (t) =>
                  t.isDirty.equals(true) &
                  (t.userId.isNull() | t.userId.equals(userId)),
            ))
          .get(),
      idOf: (r) => r.reviewStateId,
      updatedAtOf: (r) => r.updatedAt,
      toWire: (r) => reviewStateToWire(r, userId),
      markClean: (id, sentAt, serverAt) => (db.update(db.reviewStates)
            ..where(
              (t) => t.reviewStateId.equals(id) & t.updatedAt.equals(sentAt),
            ))
          .write(
        ReviewStatesCompanion(
          userId: Value(userId),
          updatedAt: Value(serverAt),
          isDirty: const Value(false),
        ),
      ),
    );

    return count;
  }

  Future<int> _push<R>({
    required String table,
    required String idColumn,
    required Future<List<R>> Function() load,
    required String Function(R) idOf,
    required DateTime Function(R) updatedAtOf,
    required Map<String, dynamic> Function(R) toWire,
    required Future<int> Function(String id, DateTime sentAt, DateTime serverAt)
        markClean,
  }) async {
    final rows = await load();
    for (var i = 0; i < rows.length; i += batchSize) {
      final chunk = rows.sublist(i, math.min(i + batchSize, rows.length));
      // 送った時点の updated_at。反映時にこれと一致する行だけ is_dirty を下ろす
      // （送信中に端末で更新された行は、次回また送る）。
      final sentAt = {for (final r in chunk) idOf(r): updatedAtOf(r)};
      final saved = await _remote.upsert(
        table,
        [for (final r in chunk) toWire(r)],
        onConflict: idColumn,
      );
      await _db.transaction(() async {
        for (final s in saved) {
          final id = s[idColumn] as String;
          final at = sentAt[id];
          if (at == null) continue;
          final serverAt = parseTs(s['updated_at']);
          final cleaned = await markClean(id, at, serverAt);
          if (cleaned == 0) _editedDuringPush[id] = serverAt;
        }
      });
    }
    return rows.length;
  }

  // ===================== pull =====================

  /// サーバの差分を取り込む（親 → 子の順）。
  Future<int> pullChanges() async {
    var count = 0;
    count += await _pull('collections', 'collection_id', _applyCollection);
    count += await _pull('items', 'item_id', _applyItem);
    count += await _pull('review_states', 'review_state_id', _applyReviewState);
    count += await _pull('explanations', 'explanation_id', _applyExplanation);
    return count;
  }

  Future<int> _pull(
    String table,
    String idColumn,
    Future<_Applied> Function(Map<String, dynamic>) apply,
  ) async {
    final cursor = await _readCursor(table);
    final since = cursor?.subtract(pullOverlap);
    var newCursor = cursor;
    // 親が端末にまだ無い行（取得の合間に作られた等）は飛ばし、
    // それ以降はカーソルを進めない（次回もう一度取りに行く）。
    var blocked = false;
    var applied = 0;

    for (var offset = 0;; offset += batchSize) {
      final page = await _remote.fetchChanged(
        table,
        idColumn: idColumn,
        since: since,
        offset: offset,
        limit: batchSize,
      );
      await _db.transaction(() async {
        for (final row in page) {
          final result = await apply(row);
          if (result == _Applied.missingParent) {
            blocked = true;
            continue;
          }
          if (result == _Applied.applied) applied++;
          if (!blocked) {
            final at = parseTs(row['updated_at']);
            if (newCursor == null || at.isAfter(newCursor!)) newCursor = at;
          }
        }
      });
      if (page.length < batchSize) break;
    }

    if (newCursor != null && newCursor != cursor) {
      await _db.into(_db.syncCursors).insertOnConflictUpdate(
            SyncCursorsCompanion.insert(
              syncTable: table,
              lastPulledAt: newCursor!,
            ),
          );
    }
    return applied;
  }

  Future<DateTime?> _readCursor(String table) async {
    final row = await (_db.select(_db.syncCursors)
          ..where((t) => t.syncTable.equals(table)))
        .getSingleOrNull();
    return row?.lastPulledAt;
  }

  /// LWW: 端末に未 push の変更があり、それがサーバの行より新しければ端末を残す。
  /// 送信中に端末で更新した行は、サーバの行が自分の送った版以前なら端末を残す。
  bool _localWins(
    String id,
    bool? localDirty,
    DateTime? localAt,
    DateTime remoteAt,
  ) {
    if (localDirty != true || localAt == null) return false;
    final pushedAt = _editedDuringPush[id];
    if (pushedAt != null && !remoteAt.isAfter(pushedAt)) return true;
    return localAt.isAfter(remoteAt);
  }

  Future<bool> _itemExists(String itemId) async =>
      await (_db.select(_db.items)..where((t) => t.itemId.equals(itemId)))
          .getSingleOrNull() !=
      null;

  Future<_Applied> _applyCollection(Map<String, dynamic> m) async {
    final row = collectionFromWire(m);
    final local = await (_db.select(_db.collections)
          ..where((t) => t.collectionId.equals(row.collectionId.value)))
        .getSingleOrNull();
    if (_localWins(
      row.collectionId.value,
      local?.isDirty,
      local?.updatedAt,
      row.updatedAt.value,
    )) {
      return _Applied.keptLocal;
    }
    await _db.into(_db.collections).insertOnConflictUpdate(row);
    return _Applied.applied;
  }

  Future<_Applied> _applyItem(Map<String, dynamic> m) async {
    final row = itemFromWire(m);
    final local = await (_db.select(_db.items)
          ..where((t) => t.itemId.equals(row.itemId.value)))
        .getSingleOrNull();
    if (_localWins(
      row.itemId.value,
      local?.isDirty,
      local?.updatedAt,
      row.updatedAt.value,
    )) {
      return _Applied.keptLocal;
    }
    final collectionId = row.collectionId.value;
    if (collectionId != null) {
      final parent = await (_db.select(_db.collections)
            ..where((t) => t.collectionId.equals(collectionId)))
          .getSingleOrNull();
      if (parent == null) return _Applied.missingParent;
    }
    await _db.into(_db.items).insertOnConflictUpdate(row);
    return _Applied.applied;
  }

  Future<_Applied> _applyReviewState(Map<String, dynamic> m) async {
    final row = reviewStateFromWire(m);
    final itemId = row.itemId.value;
    if (!await _itemExists(itemId)) return _Applied.missingParent;
    final local = await (_db.select(_db.reviewStates)
          ..where((t) => t.itemId.equals(itemId)))
        .getSingleOrNull();
    if (_localWins(
      local?.reviewStateId ?? row.reviewStateId.value,
      local?.isDirty,
      local?.updatedAt,
      row.updatedAt.value,
    )) {
      return _Applied.keptLocal;
    }
    // item_id は一意。万一 ID 違いの行が端末にあればサーバの行に置き換える。
    if (local != null && local.reviewStateId != row.reviewStateId.value) {
      await (_db.delete(_db.reviewStates)
            ..where((t) => t.reviewStateId.equals(local.reviewStateId)))
          .go();
    }
    await _db.into(_db.reviewStates).insertOnConflictUpdate(row);
    return _Applied.applied;
  }

  Future<_Applied> _applyExplanation(Map<String, dynamic> m) async {
    final row = explanationFromWire(m);
    final itemId = row.itemId.value;
    if (!await _itemExists(itemId)) return _Applied.missingParent;
    // 解説は端末で編集しないので常にサーバが正。item_id 一意なので ID 違いは置き換える。
    await (_db.delete(_db.explanations)
          ..where(
            (t) =>
                t.itemId.equals(itemId) &
                t.explanationId.equals(row.explanationId.value).not(),
          ))
        .go();
    await _db.into(_db.explanations).insertOnConflictUpdate(row);
    return _Applied.applied;
  }
}
