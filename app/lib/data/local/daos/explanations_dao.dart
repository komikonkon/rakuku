import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'explanations_dao.g.dart';

/// explanations の読み書き。生成は Edge Function が行うので、端末は表示と pull 結果の保存のみ。
@DriftAccessor(tables: [Explanations])
class ExplanationsDao extends DatabaseAccessor<AppDatabase>
    with _$ExplanationsDaoMixin {
  ExplanationsDao(super.attachedDatabase);

  /// アイテムの解説（未生成なら null）。
  Stream<ExplanationRow?> watchByItem(String itemId) =>
      (select(explanations)..where((t) => t.itemId.equals(itemId)))
          .watchSingleOrNull();

  /// サーバから受け取った解説を保存（同じ item の解説は1件なので item_id で置き換え）。
  Future<void> upsert(ExplanationsCompanion row) =>
      into(explanations).insert(
        row,
        onConflict: DoUpdate((_) => row, target: [explanations.itemId]),
      );
}
