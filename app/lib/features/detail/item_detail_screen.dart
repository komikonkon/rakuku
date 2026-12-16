import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/local/app_database.dart';
import '../../data/local/database_provider.dart';
import '../../data/repositories/item_repository.dart';
import '../../domain/models/enums.dart';
import '../common/status_style.dart';

final _itemProvider = StreamProvider.family<ItemRow?, String>(
  (ref, itemId) => ref.watch(itemRepositoryProvider).watch(itemId),
);

final _explanationProvider = StreamProvider.family<ExplanationRow?, String>(
  (ref, itemId) => ref.watch(explanationsDaoProvider).watchByItem(itemId),
);

final _statusProvider = StreamProvider.family<ReviewStatus, String>(
  (ref, itemId) => ref.watch(itemRepositoryProvider).watchStatus(itemId),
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
          if (loaded != null)
            IconButton(
              tooltip: '削除',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref),
            ),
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

/// モック S03: 見出し（英語・種別・ステータス・★）→ 意味 / コアイメージ / ニュアンス / 例文。
class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.item});

  final ItemRow item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final explanation = ref.watch(_explanationProvider(item.itemId)).value;
    final status = ref.watch(_statusProvider(item.itemId)).value ??
        ReviewStatus.notReviewed;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 24),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    item.sourceText,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ItemMeta(type: item.itemType, status: status),
                ],
              ),
            ),
            BookmarkStar(
              bookmarked: item.isBookmarked,
              size: 28,
              onPressed: () => ref.read(itemRepositoryProvider).setBookmarked(
                    item.itemId,
                    bookmarked: !item.isBookmarked,
                  ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: explanation == null
              ? const _Section(
                  title: '解説',
                  muted: true,
                  child: Text('AI 解説はまだ生成されていません（生成機能は今後実装します）'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_has(explanation.meaning))
                      _Section(title: '意味', child: Text(explanation.meaning!)),
                    if (_has(explanation.coreImage))
                      _Section(
                        title: 'コアイメージ',
                        muted: true,
                        child: Text(explanation.coreImage!),
                      ),
                    if (_has(explanation.nuance))
                      _Section(
                        title: 'ニュアンス',
                        muted: true,
                        child: Text(explanation.nuance!),
                      ),
                    if (explanation.examples.isNotEmpty)
                      _Section(
                        title: '例文',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, e) in explanation.examples.indexed)
                              Padding(
                                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.en),
                                    Text(
                                      e.ja,
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  static bool _has(String? text) => text != null && text.isNotEmpty;
}

/// 見出し（小さなミュートの太字）＋カード。
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.muted = false,
  });

  final String title;
  final Widget child;

  /// 本文をミュート色にする（モック: コアイメージ・ニュアンス）。
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                height: 1.6,
                color: muted ? AppColors.muted : AppColors.text,
              ),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}
