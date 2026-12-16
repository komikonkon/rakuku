import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/enums.dart';
import '../local/app_database.dart';
import '../local/daos/items_dao.dart';
import '../local/database_provider.dart';
import '../sync/sync_controller.dart';

/// 一覧の1行（アイテム・学習状態・意味）。意味は AI 解説が生成されるまで null。
typedef ItemEntry = ({ItemRow item, ReviewStatus status, String? meaning});

/// アイテムの読み書き。書き込みは端末 DB に即時反映し、その後で同期を依頼する
/// （画面はオフラインでもすぐ更新される。送信は裏で行う）。
class ItemRepository {
  ItemRepository(this._items, {void Function()? onLocalChange})
      : _onLocalChange = onLocalChange ?? _noop;

  final ItemsDao _items;
  final void Function() _onLocalChange;

  static void _noop() {}

  /// 一覧（新しい順）。
  Stream<List<ItemEntry>> watchList({bool bookmarkedOnly = false}) =>
      _items.watchListRows(bookmarkedOnly: bookmarkedOnly).map(
            (rows) => [
              for (final (item, state, explanation) in rows)
                (
                  item: item,
                  status: state?.status ?? ReviewStatus.notReviewed,
                  meaning: explanation?.meaning,
                ),
            ],
          );

  /// 1件の学習状態（詳細画面のバッジ用）。
  Stream<ReviewStatus> watchStatus(String itemId) => _items
      .watchReviewState(itemId)
      .map((state) => state?.status ?? ReviewStatus.notReviewed);

  /// 1件（削除されたら null）。
  Stream<ItemRow?> watch(String itemId) => _items.watchById(itemId);

  /// 保存する。空白を含めばフレーズ、含まなければ単語として扱う。
  Future<ItemRow> add(
    String text, {
    InputMethod inputMethod = InputMethod.manual,
  }) async {
    final normalized = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) {
      throw ArgumentError.value(text, 'text', 'must not be empty');
    }
    final item = await _items.createItem(
      sourceText: normalized,
      itemType: itemTypeOf(normalized),
      inputMethod: inputMethod,
    );
    _onLocalChange();
    return item;
  }

  Future<void> setBookmarked(String itemId, {required bool bookmarked}) async {
    await _items.setBookmarked(itemId, bookmarked: bookmarked);
    _onLocalChange();
  }

  /// 削除（墓石）。
  Future<void> delete(String itemId) async {
    await _items.softDelete(itemId);
    _onLocalChange();
  }

  static ItemType itemTypeOf(String text) =>
      text.trim().contains(' ') ? ItemType.phrase : ItemType.word;
}

final itemRepositoryProvider = Provider<ItemRepository>((ref) {
  return ItemRepository(
    ref.watch(itemsDaoProvider),
    onLocalChange: () => ref.read(syncControllerProvider.notifier).sync(),
  );
});
