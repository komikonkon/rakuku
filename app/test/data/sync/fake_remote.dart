import 'package:rakuku/data/remote/sync_remote.dart';

/// テスト用のサーバ。PostgREST + トリガの振る舞いのうち同期に関わる部分を真似る:
/// upsert した行の updated_at はサーバ時刻（1回ごとに1秒進む）になる。
class FakeServer {
  FakeServer({DateTime? start}) : now = start ?? DateTime.utc(2026, 12, 15, 10);

  DateTime now;
  final Map<String, Map<String, Map<String, dynamic>>> tables = {};

  static const idColumns = {
    'collections': 'collection_id',
    'items': 'item_id',
    'review_states': 'review_state_id',
    'explanations': 'explanation_id',
  };

  String _tick() {
    now = now.add(const Duration(seconds: 1));
    return now.toIso8601String();
  }

  Map<String, Map<String, dynamic>> table(String name) =>
      tables.putIfAbsent(name, () => {});

  /// 行を保存（insert か update）。updated_at はサーバ時刻、created_at は insert 時のみ既定値。
  Map<String, dynamic> save(String name, Map<String, dynamic> row) {
    final id = row[idColumns[name]] as String;
    final existing = table(name)[id];
    final at = _tick();
    final merged = {
      if (existing == null) 'created_at': at,
      ...?existing,
      ...row,
      'updated_at': at,
    };
    table(name)[id] = merged;
    return Map.of(merged);
  }

  Map<String, dynamic>? row(String name, String id) => table(name)[id];
}

class FakeRemote implements SyncRemote {
  FakeRemote(this.server, {this.userId = 'user-1'});

  final FakeServer server;
  String? userId;
  bool online = true;

  /// upsert ごとの送信内容（テーブル名, 行）。
  final List<(String, List<Map<String, dynamic>>)> upserts = [];

  /// upsert の直前に呼ばれる（送信中に端末で更新される状況を作る）。
  Future<void> Function()? beforeUpsert;

  void _checkOnline() {
    if (!online) throw StateError('offline');
  }

  @override
  String? get currentUserId => userId;

  @override
  Future<String> ensureSignedIn() async {
    _checkOnline();
    return userId ??= 'user-anon';
  }

  @override
  Future<List<Map<String, dynamic>>> upsert(
    String table,
    List<Map<String, dynamic>> rows, {
    required String onConflict,
  }) async {
    _checkOnline();
    await beforeUpsert?.call();
    upserts.add((table, rows));
    return [for (final r in rows) server.save(table, r)];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchChanged(
    String table, {
    required String idColumn,
    required DateTime? since,
    required int offset,
    required int limit,
  }) async {
    _checkOnline();
    final rows = server.table(table).values.where((r) {
      if (since == null) return true;
      return !DateTime.parse(r['updated_at'] as String).isBefore(since);
    }).toList()
      ..sort((a, b) {
        final c =
            (a['updated_at'] as String).compareTo(b['updated_at'] as String);
        return c != 0
            ? c
            : (a[idColumn] as String).compareTo(b[idColumn] as String);
      });
    return rows.skip(offset).take(limit).map(Map.of).toList();
  }
}
