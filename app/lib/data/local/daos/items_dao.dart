import 'package:drift/drift.dart';

import '../../../core/ids.dart';
import '../../../domain/models/enums.dart';
import '../app_database.dart';
import '../tables.dart';

part 'items_dao.g.dart';

/// items の読み書き。削除は墓石（deleted_at）で、読み取りは常に未削除の行だけを返す。
@DriftAccessor(tables: [Items, ReviewStates, Explanations])
class ItemsDao extends DatabaseAccessor<AppDatabase> with _$ItemsDaoMixin {
  ItemsDao(super.attachedDatabase);

  /// 一覧（新しい順）。[bookmarkedOnly] でブックマークのみに絞る。
  Stream<List<ItemRow>> watchItems({bool bookmarkedOnly = false}) {
    final query = select(items)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    if (bookmarkedOnly) {
      query.where((t) => t.isBookmarked.equals(true));
    }
    return query.watch();
  }

  /// 一覧（新しい順）を学習状態・解説つきで。まだ無いもの（同期の途中・解説未生成）は null。
  Stream<List<(ItemRow, ReviewStateRow?, ExplanationRow?)>> watchListRows({
    bool bookmarkedOnly = false,
  }) {
    final query = select(items).join([
      leftOuterJoin(reviewStates, reviewStates.itemId.equalsExp(items.itemId)),
      leftOuterJoin(explanations, explanations.itemId.equalsExp(items.itemId)),
    ])
      ..where(items.deletedAt.isNull())
      ..orderBy([OrderingTerm.desc(items.createdAt)]);
    if (bookmarkedOnly) {
      query.where(items.isBookmarked.equals(true));
    }
    return query.watch().map(
          (rows) => [
            for (final r in rows)
              (
                r.readTable(items),
                r.readTableOrNull(reviewStates),
                r.readTableOrNull(explanations),
              ),
          ],
        );
  }

  /// アイテムの学習状態の監視（詳細画面用）。
  Stream<ReviewStateRow?> watchReviewState(String itemId) =>
      (select(reviewStates)..where((t) => t.itemId.equals(itemId)))
          .watchSingleOrNull();

  /// 1件取得（削除済みは null）。
  Future<ItemRow?> findById(String itemId) => (select(items)
        ..where((t) => t.itemId.equals(itemId) & t.deletedAt.isNull()))
      .getSingleOrNull();

  /// 詳細画面用の監視（削除されたら null が流れる）。
  Stream<ItemRow?> watchById(String itemId) => (select(items)
        ..where((t) => t.itemId.equals(itemId) & t.deletedAt.isNull()))
      .watchSingleOrNull();

  /// アイテムを保存し、同時に学習状態（not_reviewed）を作る（ER図: items と review_states は 1対1）。
  Future<ItemRow> createItem({
    required String sourceText,
    required ItemType itemType,
    required InputMethod inputMethod,
    String? sourceUrl,
    String? sourceApp,
    String? collectionId,
    String? userId,
  }) {
    return transaction(() async {
      final now = attachedDatabase.now();
      final itemId = newId();
      final item = await into(items).insertReturning(
        ItemsCompanion.insert(
          itemId: itemId,
          userId: Value(userId),
          collectionId: Value(collectionId),
          sourceText: sourceText,
          itemType: itemType,
          inputMethod: inputMethod,
          sourceUrl: Value(sourceUrl),
          sourceApp: Value(sourceApp),
          genStatus: GenStatus.newItem,
          createdAt: now,
          updatedAt: now,
          isDirty: const Value(true),
        ),
      );
      await into(reviewStates).insert(
        ReviewStatesCompanion.insert(
          reviewStateId: newId(),
          itemId: itemId,
          userId: Value(userId),
          status: ReviewStatus.notReviewed,
          createdAt: now,
          updatedAt: now,
          isDirty: const Value(true),
        ),
      );
      return item;
    });
  }

  /// ブックマークの切り替え。
  Future<void> setBookmarked(String itemId, {required bool bookmarked}) =>
      _touch(itemId, ItemsCompanion(isBookmarked: Value(bookmarked)));

  /// 解説の生成状態を更新（生成依頼の結果反映など）。
  Future<void> setGenStatus(String itemId, GenStatus status) =>
      _touch(itemId, ItemsCompanion(genStatus: Value(status)));

  /// 削除（墓石）。行は残し、deleted_at を立てて通常の変更として同期する。
  Future<void> softDelete(String itemId) {
    final now = attachedDatabase.now();
    return _touch(itemId, ItemsCompanion(deletedAt: Value(now)), now: now);
  }

  /// 未削除の行に [changes] を適用し、updated_at と is_dirty を立てる。
  Future<void> _touch(String itemId, ItemsCompanion changes, {DateTime? now}) {
    final at = now ?? attachedDatabase.now();
    return (update(items)
          ..where((t) => t.itemId.equals(itemId) & t.deletedAt.isNull()))
        .write(
      changes.copyWith(updatedAt: Value(at), isDirty: const Value(true)),
    );
  }
}
