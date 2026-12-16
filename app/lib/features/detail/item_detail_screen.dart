import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/local/app_database.dart';
import '../../data/local/database_provider.dart';
import '../../data/repositories/item_repository.dart';
import '../common/status_style.dart';

final _itemProvider = StreamProvider.family<ItemRow?, String>(
  (ref, itemId) => ref.watch(itemRepositoryProvider).watch(itemId),
);

final _explanationProvider = StreamProvider.family<ExplanationRow?, String>(
  (ref, itemId) => ref.watch(explanationsDaoProvider).watchByItem(itemId),
);

/// S03 アイテム詳細。解説の生成・音声は後続（Edge Function 実装後）。
class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({required this.itemId, super.key});

  final String itemId;

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    // D01 削除確認ダイアログ
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('削除しますか？'),
        content: const Text('このアイテムと学習記録を削除します。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.statusWeak),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ref.read(itemRepositoryProvider).delete(itemId);
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(_itemProvider(itemId));
    final loaded = item.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('詳細'),
        actions: [
          if (loaded != null) ...[
            IconButton(
              tooltip: loaded.isBookmarked ? 'ブックマークを外す' : 'ブックマークする',
              icon: Icon(
                loaded.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
              ),
              onPressed: () => ref.read(itemRepositoryProvider).setBookmarked(
                    itemId,
                    bookmarked: !loaded.isBookmarked,
                  ),
            ),
            IconButton(
              tooltip: '削除',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ],
      ),
      body: item.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('読み込みに失敗しました\n$e')),
        data: (row) => row == null
            ? const Center(child: Text('このアイテムは見つかりません（削除済み）'))
            : _DetailBody(item: row),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.item});

  final ItemRow item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final explanation = ref.watch(_explanationProvider(item.itemId)).value;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SmallBadge(text: item.itemType.label, color: AppColors.accent),
        ),
        const SizedBox(height: 8),
        SelectableText(
          item.sourceText,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 20),
        if (explanation == null)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'AI 解説はまだありません（生成機能は今後実装します）',
                style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
              ),
            ),
          )
        else ...[
          _Section(title: '意味', body: explanation.meaning),
          _Section(title: 'コアイメージ', body: explanation.coreImage),
          _Section(title: 'ニュアンス', body: explanation.nuance),
          if (explanation.examples.isNotEmpty)
            _Section(
              title: '例文',
              body: explanation.examples
                  .map((e) => '${e.en}\n${e.ja}')
                  .join('\n\n'),
            ),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final text = body;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(height: 1.6)),
        ],
      ),
    );
  }
}
