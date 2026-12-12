import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/example_sentence.dart';
import 'converters.dart';
import 'daos/explanations_dao.dart';
import 'daos/items_dao.dart';
import 'daos/review_states_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// 端末のローカル DB（Drift / SQLite）。画面は常にここを読む（offline-first）。
///
/// コード生成: `dart run build_runner build`（*.g.dart は gitignore 済み）
@DriftDatabase(
  tables: [
    Collections,
    Items,
    Explanations,
    Audios,
    ReviewStates,
    SyncCursors,
  ],
  daos: [ItemsDao, ReviewStatesDao, ExplanationsDao],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] を省略すると端末のアプリ用ディレクトリに `rakuku.sqlite` を開く。
  /// テストでは `NativeDatabase.memory()` を渡す。
  /// [clock] は更新日時の採番に使う（テストで固定するため差し替え可能）。
  AppDatabase({QueryExecutor? executor, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(executor ?? driftDatabase(name: 'rakuku'));

  final DateTime Function() _clock;

  /// 現在時刻（UTC）。行の created_at / updated_at / deleted_at に使う。
  DateTime now() => _clock().toUtc();

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // SQLite は既定で外部キー制約が無効。サーバと同じく有効にする。
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
