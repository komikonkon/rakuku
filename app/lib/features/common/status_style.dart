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

/// 小さなラベル（ステータスバッジ・種別ラベル）。
class SmallBadge extends StatelessWidget {
  const SmallBadge({required this.text, required this.color, super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
