import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/env.dart';
import '../../data/repositories/item_repository.dart';
import '../../data/sync/sync_controller.dart';
import '../common/status_style.dart';

/// 一覧（引数: ブックマークのみか）。端末 DB を監視し、同期で届いた変更もそのまま反映される。
final itemListProvider =
    StreamProvider.family<List<ItemEntry>, bool>((ref, bookmarkedOnly) {
  return ref
      .watch(itemRepositoryProvider)
      .watchList(bookmarkedOnly: bookmarkedOnly);
});

/// S02 ホーム（アイテム一覧）。
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _bookmarkedOnly = false;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemListProvider(_bookmarkedOnly));

    return Scaffold(
      appBar: AppBar(
        title: const Text('マイ単語帳'),
        actions: [
          const _SyncIndicator(),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: '設定',
            onPressed: () => context.goNamed('settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          if (!Env.isSupabaseConfigured) const _NotConfiguredBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                FilterOption(
                  label: 'すべて',
                  selected: !_bookmarkedOnly,
                  onSelected: () => setState(() => _bookmarkedOnly = false),
                ),
                const SizedBox(width: 8),
                FilterOption(
                  label: '★ ブックマーク',
                  selected: _bookmarkedOnly,
                  onSelected: () => setState(() => _bookmarkedOnly = true),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(syncControllerProvider.notifier).sync(),
              child: items.when(
                data: (entries) => entries.isEmpty
                    ? _EmptyList(bookmarkedOnly: _bookmarkedOnly)
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        itemCount: entries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) =>
                            _ItemTile(entry: entries[i]),
                      ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('読み込みに失敗しました\n$e')),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'アイテムを追加',
        onPressed: () => context.goNamed('add'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// 一覧の1行（モック: 英語＋★ / 意味 / 種別・ステータス）。
class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.entry});

  final ItemEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = entry.item;
    final meaning = entry.meaning;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.goNamed(
          'itemDetail',
          pathParameters: {'id': item.itemId},
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.sourceText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  BookmarkStar(
                    bookmarked: item.isBookmarked,
                    onPressed: () =>
                        ref.read(itemRepositoryProvider).setBookmarked(
                              item.itemId,
                              bookmarked: !item.isBookmarked,
                            ),
                  ),
                ],
              ),
              if (meaning != null && meaning.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    meaning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ),
              const SizedBox(height: 8),
              ItemMeta(type: item.itemType, status: entry.status),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.bookmarkedOnly});

  final bool bookmarkedOnly;

  @override
  Widget build(BuildContext context) {
    // 引っ張って更新できるよう、空でもスクロール可能にする。
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
      children: [
        Icon(
          bookmarkedOnly ? Icons.star_border : Icons.menu_book_outlined,
          size: 48,
          color: AppColors.muted,
        ),
        const SizedBox(height: 12),
        Text(
          bookmarkedOnly
              ? 'ブックマークしたアイテムはありません'
              : 'まだアイテムがありません\n右下の ＋ から英単語やフレーズを保存しましょう',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, height: 1.6),
        ),
      ],
    );
  }
}

/// 同期状態（D04）。失敗時はタップで再試行。
class _SyncIndicator extends ConsumerWidget {
  const _SyncIndicator();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(syncControllerProvider.select((s) => s.phase));
    void retry() => ref.read(syncControllerProvider.notifier).sync();
    return switch (phase) {
      SyncPhase.disabled => const SizedBox.shrink(),
      SyncPhase.syncing => const Padding(
          padding: EdgeInsets.all(14),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      SyncPhase.idle => IconButton(
          tooltip: '同期済み',
          icon: const Icon(Icons.cloud_done_outlined),
          onPressed: retry,
        ),
      SyncPhase.failed => IconButton(
          tooltip: '同期できませんでした（変更は端末に保存済み）。タップで再試行',
          icon:
              const Icon(Icons.cloud_off_outlined, color: AppColors.statusWeak),
          onPressed: retry,
        ),
    };
  }
}

class _NotConfiguredBanner extends StatelessWidget {
  const _NotConfiguredBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Supabase 未設定で起動中（端末内だけで動作し、同期しません）。\n'
            '--dart-define-from-file=env.json を付けて実行すると接続します。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}
