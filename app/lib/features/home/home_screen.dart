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
                ChoiceChip(
                  label: const Text('すべて'),
                  selected: !_bookmarkedOnly,
                  onSelected: (_) => setState(() => _bookmarkedOnly = false),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('ブックマーク'),
                  selected: _bookmarkedOnly,
                  onSelected: (_) => setState(() => _bookmarkedOnly = true),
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
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                        itemCount: entries.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 88, 12),
          child: FilledButton.icon(
            onPressed: () => context.goNamed('reviewConfig'),
            icon: const Icon(Icons.school_outlined),
            label: const Text('復習へ'),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'アイテムを追加',
        onPressed: () => context.goNamed('add'),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.entry});

  final ItemEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = entry.item;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
        title: Text(
          item.sourceText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              SmallBadge(text: entry.status.label, color: entry.status.color),
              const SizedBox(width: 6),
              SmallBadge(text: item.itemType.label, color: AppColors.accent),
            ],
          ),
        ),
        trailing: IconButton(
          tooltip: item.isBookmarked ? 'ブックマークを外す' : 'ブックマークする',
          icon: Icon(
            item.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
            color: item.isBookmarked ? AppColors.primary : AppColors.muted,
          ),
          onPressed: () => ref
              .read(itemRepositoryProvider)
              .setBookmarked(item.itemId, bookmarked: !item.isBookmarked),
        ),
        onTap: () => context.goNamed(
          'itemDetail',
          pathParameters: {'id': item.itemId},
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
          bookmarkedOnly ? Icons.bookmark_border : Icons.menu_book_outlined,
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
