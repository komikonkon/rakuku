import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/models/enums.dart';

/// 学習ステータスの表示名と色（要件定義書 §5.9 / UIトークン）。
extension ReviewStatusStyle on ReviewStatus {
  String get label => switch (this) {
        ReviewStatus.notReviewed => '未復習',
        ReviewStatus.weak => '苦手',
        ReviewStatus.vague => 'うろ覚え',
        ReviewStatus.learned => '覚えた',
      };

  Color get color => switch (this) {
        ReviewStatus.notReviewed => AppColors.statusNew,
        ReviewStatus.weak => AppColors.statusWeak,
        ReviewStatus.vague => AppColors.statusVague,
        ReviewStatus.learned => AppColors.statusLearned,
      };
}

extension ItemTypeStyle on ItemType {
  String get label => switch (this) {
        ItemType.word => '単語',
        ItemType.phrase => 'フレーズ',
      };
}

/// 学習ステータスのバッジ（モック: 淡い地色の丸いラベル）。
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {this.text, super.key});

  final ReviewStatus status;

  /// 表示文言（省略時はステータス名）。
  final String? text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text ?? status.label,
        style: TextStyle(
          color: status.color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// 種別ラベル（モック: Accent 色の枠線だけの角丸ラベル）。
class ItemTypeLabel extends StatelessWidget {
  const ItemTypeLabel(this.type, {super.key});

  final ItemType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.accent),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        type.label,
        style: const TextStyle(color: AppColors.accent, fontSize: 11),
      ),
    );
  }
}

/// 種別 → ステータスの並び（モックの一覧・詳細で共通）。
class ItemMeta extends StatelessWidget {
  const ItemMeta({required this.type, required this.status, super.key});

  final ItemType type;
  final ReviewStatus status;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ItemTypeLabel(type),
        const SizedBox(width: 6),
        StatusBadge(status),
      ],
    );
  }
}

/// ブックマーク（モック: ★ / ☆）。
class BookmarkStar extends StatelessWidget {
  const BookmarkStar({
    required this.bookmarked,
    required this.onPressed,
    this.size = 22,
    super.key,
  });

  final bool bookmarked;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: bookmarked ? 'ブックマークを外す' : 'ブックマークする',
      iconSize: size,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
      padding: EdgeInsets.zero,
      icon: Icon(
        bookmarked ? Icons.star : Icons.star_border,
        color: bookmarked ? AppColors.text : AppColors.muted,
      ),
      onPressed: onPressed,
    );
  }
}

/// 絞り込みチップ（モック: 選択中は Primary 塗り＋白文字、未選択は枠線＋ミュート文字）。
/// 復習設定（出題数・出題対象）でも使う。
class FilterOption extends StatelessWidget {
  const FilterOption({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      labelStyle: TextStyle(
        fontSize: 13,
        color: selected ? Colors.white : AppColors.muted,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      onSelected: (_) => onSelected(),
    );
  }
}
