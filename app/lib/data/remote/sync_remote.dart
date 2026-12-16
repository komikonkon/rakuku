import 'package:supabase_flutter/supabase_flutter.dart';

/// 同期処理から見たサーバ。テストでは偽物に差し替える。
///
/// 行は PostgREST と同じ形（snake_case の列名 → JSON 値）でやり取りする。
abstract interface class SyncRemote {
  /// サインイン中のユーザー ID（未サインインなら null）。
  String? get currentUserId;

  /// 未サインインなら匿名サインインする。失敗（オフライン等）なら例外。
  Future<String> ensureSignedIn();

  /// [rows] を upsert し、サーバに保存された行（updated_at はサーバ時刻）を返す。
  Future<List<Map<String, dynamic>>> upsert(
    String table,
    List<Map<String, dynamic>> rows, {
    required String onConflict,
  });

  /// `updated_at >= since` の行を updated_at → [idColumn] の昇順で、
  /// [offset] から最大 [limit] 件返す。[since] が null なら全件。
  Future<List<Map<String, dynamic>>> fetchChanged(
    String table, {
    required String idColumn,
    required DateTime? since,
    required int offset,
    required int limit,
  });
}

/// Supabase（PostgREST）実装。見える行は RLS で本人の分に限られる。
class SupabaseSyncRemote implements SyncRemote {
  SupabaseSyncRemote(this._client);

  final SupabaseClient _client;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<String> ensureSignedIn() async {
    final current = _client.auth.currentUser;
    if (current != null) return current.id;
    final res = await _client.auth.signInAnonymously();
    final user = res.user;
    if (user == null) throw StateError('anonymous sign-in returned no user');
    return user.id;
  }

  @override
  Future<List<Map<String, dynamic>>> upsert(
    String table,
    List<Map<String, dynamic>> rows, {
    required String onConflict,
  }) async {
    if (rows.isEmpty) return const [];
    final res =
        await _client.from(table).upsert(rows, onConflict: onConflict).select();
    return List<Map<String, dynamic>>.from(res);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchChanged(
    String table, {
    required String idColumn,
    required DateTime? since,
    required int offset,
    required int limit,
  }) async {
    var query = _client.from(table).select();
    if (since != null) {
      query = query.gte('updated_at', since.toUtc().toIso8601String());
    }
    final res = await query
        .order('updated_at', ascending: true)
        .order(idColumn, ascending: true)
        .range(offset, offset + limit - 1);
    return List<Map<String, dynamic>>.from(res);
  }
}
