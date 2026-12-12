import 'package:drift/drift.dart';

import '../../../domain/models/enums.dart';
import '../app_database.dart';
import '../tables.dart';

part 'review_states_dao.g.dart';

/// review_states の読み書き。出題順の決定などの判断はドメイン層（復習ロジック）で行う。
@DriftAccessor(tables: [ReviewStates, Items])
class ReviewStatesDao extends DatabaseAccessor<AppDatabase>
    with _$ReviewStatesDaoMixin {
  ReviewStatesDao(super.attachedDatabase);

  /// アイテムの学習状態。
  Future<ReviewStateRow?> findByItem(String itemId) =>
      (select(reviewStates)..where((t) => t.itemId.equals(itemId)))
          .getSingleOrNull();

  /// 復習対象の候補（削除されていないアイテムとその学習状態）。
  /// [bookmarkedOnly] でブックマークのみに絞る。
  Future<List<(ItemRow, ReviewStateRow)>> reviewCandidates({
    bool bookmarkedOnly = false,
  }) async {
    final query = select(items).join([
      innerJoin(reviewStates, reviewStates.itemId.equalsExp(items.itemId)),
    ])
      ..where(items.deletedAt.isNull());
    if (bookmarkedOnly) {
      query.where(items.isBookmarked.equals(true));
    }
    final rows = await query.get();
    return [
      for (final r in rows) (r.readTable(items), r.readTable(reviewStates)),
    ];
  }

  /// 1問ぶんの復習結果を記録する。[status] は復習ロジックが決めた遷移後の状態。
  Future<void> recordResult({
    required String itemId,
    required ReviewStatus status,
    required bool usedHint,
    required bool revealed,
    required bool correct,
  }) {
    return transaction(() async {
      final current = await findByItem(itemId);
      if (current == null) {
        throw StateError('review_state not found for item $itemId');
      }
      final now = attachedDatabase.now();
      await (update(reviewStates)
            ..where((t) => t.reviewStateId.equals(current.reviewStateId)))
          .write(
        ReviewStatesCompanion(
          status: Value(status),
          lastReviewedAt: Value(now),
          lastUsedHint: Value(usedHint),
          lastRevealed: Value(revealed),
          lastCorrect: Value(correct),
          reviewCount: Value(current.reviewCount + 1),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
    });
  }
}
