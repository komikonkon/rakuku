import 'package:drift/drift.dart';

import '../../domain/models/enums.dart';
import 'converters.dart';

// 端末側テーブル。サーバ（supabase/migrations）と同じテーブル名・列名
// （Drift がクラス名・getter 名を snake_case に変換）で持ち、同期用の列を足す。
// 同期方式: docs/design/sync.md
//
// サーバとの差分:
// - user_id は端末では nullable。オフラインの初回起動ではまだユーザーが無いため。
//   push 時に現在のユーザー ID を入れる。
// - is_dirty（未 push の変更あり）は端末だけの列。
// - 日時は UTC で保存する（build.yaml で ISO-8601 文字列として保存）。

/// 端末で変更し push する行に付ける列。
mixin SyncTracked on Table {
  /// 未 push の変更がある。端末で変更したら true、push 成功で false。
  BoolColumn get isDirty => boolean().withDefault(const Constant(false))();
}

/// collections（単語帳。MVP は既定1件想定）
@DataClassName('CollectionRow')
class Collections extends Table with SyncTracked {
  TextColumn get collectionId => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// 墓石。null 以外なら削除済み（一覧等には出さない）。
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {collectionId};
}

/// items（保存アイテム）
@DataClassName('ItemRow')
class Items extends Table with SyncTracked {
  TextColumn get itemId => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get collectionId => text()
      .nullable()
      .references(Collections, #collectionId, onDelete: KeyAction.setNull)();
  TextColumn get sourceText => text()();
  TextColumn get itemType =>
      text().map(const WireEnumConverter(ItemType.values))();
  TextColumn get inputMethod =>
      text().map(const WireEnumConverter(InputMethod.values))();
  TextColumn get sourceUrl => text().nullable()();
  TextColumn get sourceApp => text().nullable()();
  BoolColumn get isBookmarked =>
      boolean().withDefault(const Constant(false))();
  TextColumn get genStatus =>
      text().map(const WireEnumConverter(GenStatus.values))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// 墓石。null 以外なら削除済み（一覧・復習には出さない）。
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {itemId};
}

/// explanations（AI解説。items と 1対0/1）。Edge Function が生成するので端末は pull のみ。
@DataClassName('ExplanationRow')
class Explanations extends Table {
  TextColumn get explanationId => text()();
  TextColumn get itemId => text()
      .unique()
      .references(Items, #itemId, onDelete: KeyAction.cascade)();
  TextColumn get meaning => text().nullable()();
  TextColumn get coreImage => text().nullable()();
  TextColumn get nuance => text().nullable()();
  TextColumn get examples => text()
      .map(const ExampleListConverter())
      .withDefault(const Constant('[]'))();
  TextColumn get model => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {explanationId};
}

/// audios（クラウド TTS 時のみ。MVP 未使用・同期対象外。サーバと同型にするため定義だけ置く）
@DataClassName('AudioRow')
class Audios extends Table {
  TextColumn get audioId => text()();
  TextColumn get itemId =>
      text().references(Items, #itemId, onDelete: KeyAction.cascade)();
  TextColumn get target =>
      text().map(const WireEnumConverter(AudioTarget.values))();
  TextColumn get storagePath => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {audioId};
}

/// review_states（学習状態。items と 1対1。アイテム作成時に同時に作る）
@DataClassName('ReviewStateRow')
class ReviewStates extends Table with SyncTracked {
  TextColumn get reviewStateId => text()();
  TextColumn get itemId => text()
      .unique()
      .references(Items, #itemId, onDelete: KeyAction.cascade)();
  TextColumn get userId => text().nullable()();
  TextColumn get status =>
      text().map(const WireEnumConverter(ReviewStatus.values))();
  DateTimeColumn get lastReviewedAt => dateTime().nullable()();
  BoolColumn get lastUsedHint => boolean().nullable()();
  BoolColumn get lastRevealed => boolean().nullable()();
  BoolColumn get lastCorrect => boolean().nullable()();
  IntColumn get reviewCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {reviewStateId};
}

/// 差分 pull の位置（テーブルごとに、前回取り込んだ updated_at の最大値）。端末専用。
@DataClassName('SyncCursorRow')
class SyncCursors extends Table {
  TextColumn get syncTable => text()();
  DateTimeColumn get lastPulledAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {syncTable};
}
