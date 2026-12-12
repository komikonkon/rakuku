import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rakuku/data/local/app_database.dart';
import 'package:rakuku/domain/models/enums.dart';
import 'package:rakuku/domain/models/example_sentence.dart';

void main() {
  late AppDatabase db;
  late DateTime clock;

  setUp(() {
    clock = DateTime.utc(2026, 12, 12, 9);
    db = AppDatabase(
      executor: NativeDatabase.memory(),
      clock: () => clock,
    );
  });

  tearDown(() => db.close());

  Future<ItemRow> save(String text, {ItemType type = ItemType.phrase}) =>
      db.itemsDao.createItem(
        sourceText: text,
        itemType: type,
        inputMethod: InputMethod.manual,
      );

  group('ItemsDao', () {
    test('保存すると学習状態（not_reviewed）も作られ、両方が未 push になる', () async {
      final item = await save('take it with a grain of salt');

      expect(item.genStatus, GenStatus.newItem);
      expect(item.isDirty, isTrue);
      expect(item.createdAt, clock);
      // UUIDv7（バージョン桁が 7）
      expect(item.itemId[14], '7');

      final state = await db.reviewStatesDao.findByItem(item.itemId);
      expect(state, isNotNull);
      expect(state!.status, ReviewStatus.notReviewed);
      expect(state.reviewCount, 0);
      expect(state.isDirty, isTrue);
    });

    test('列挙型はサーバと同じ文字列で保存される', () async {
      final item = await save('serendipity', type: ItemType.word);
      final row = await db
          .customSelect(
            'SELECT i.item_type, i.gen_status, r.status FROM items i '
            'JOIN review_states r ON r.item_id = i.item_id WHERE i.item_id = ?',
            variables: [Variable.withString(item.itemId)],
          )
          .getSingle();
      expect(row.read<String>('item_type'), 'word');
      expect(row.read<String>('gen_status'), 'new');
      expect(row.read<String>('status'), 'not_reviewed');
    });

    test('一覧は新しい順で、ブックマークで絞り込める', () async {
      final a = await save('first');
      clock = clock.add(const Duration(minutes: 1));
      final b = await save('second');
      await db.itemsDao.setBookmarked(a.itemId, bookmarked: true);

      final all = await db.itemsDao.watchItems().first;
      expect(all.map((e) => e.itemId), [b.itemId, a.itemId]);

      final bookmarked =
          await db.itemsDao.watchItems(bookmarkedOnly: true).first;
      expect(bookmarked.map((e) => e.itemId), [a.itemId]);
    });

    test('削除は墓石：行は残り、一覧・取得・復習候補から消える', () async {
      final item = await save('to be deleted');
      clock = clock.add(const Duration(hours: 1));
      await db.itemsDao.softDelete(item.itemId);

      expect(await db.itemsDao.watchItems().first, isEmpty);
      expect(await db.itemsDao.findById(item.itemId), isNull);
      expect(await db.reviewStatesDao.reviewCandidates(), isEmpty);

      final raw = await (db.select(db.items)
            ..where((t) => t.itemId.equals(item.itemId)))
          .getSingle();
      expect(raw.deletedAt, clock);
      expect(raw.updatedAt, clock);
      expect(raw.isDirty, isTrue);
    });

    test('削除済みのアイテムは更新できない', () async {
      final item = await save('gone');
      await db.itemsDao.softDelete(item.itemId);
      await db.itemsDao.setBookmarked(item.itemId, bookmarked: true);

      final raw = await (db.select(db.items)
            ..where((t) => t.itemId.equals(item.itemId)))
          .getSingle();
      expect(raw.isBookmarked, isFalse);
    });
  });

  group('ReviewStatesDao', () {
    test('復習結果を記録すると回数・日時・状態が更新される', () async {
      final item = await save('break the ice');
      clock = clock.add(const Duration(days: 1));

      await db.reviewStatesDao.recordResult(
        itemId: item.itemId,
        status: ReviewStatus.vague,
        usedHint: true,
        revealed: false,
        correct: true,
      );

      final state = (await db.reviewStatesDao.findByItem(item.itemId))!;
      expect(state.status, ReviewStatus.vague);
      expect(state.reviewCount, 1);
      expect(state.lastReviewedAt, clock);
      expect(state.lastUsedHint, isTrue);
      expect(state.lastCorrect, isTrue);
      expect(state.updatedAt, clock);
    });

    test('復習候補はブックマークで絞り込める', () async {
      final a = await save('a');
      await save('b');
      await db.itemsDao.setBookmarked(a.itemId, bookmarked: true);

      expect(await db.reviewStatesDao.reviewCandidates(), hasLength(2));
      final only =
          await db.reviewStatesDao.reviewCandidates(bookmarkedOnly: true);
      expect(only.single.$1.itemId, a.itemId);
    });
  });

  group('ExplanationsDao', () {
    test('解説は item ごとに1件で、同じ item への保存は置き換えになる', () async {
      final item = await save('hit the nail on the head');
      ExplanationsCompanion row(String id, String meaning) =>
          ExplanationsCompanion.insert(
            explanationId: id,
            itemId: item.itemId,
            meaning: Value(meaning),
            examples: const Value([ExampleSentence(en: 'You hit it.', ja: 'その通り。')]),
            createdAt: clock,
            updatedAt: clock,
          );

      await db.explanationsDao.upsert(row('e1', '的を射る'));
      await db.explanationsDao.upsert(row('e1', 'まさにその通り'));

      final saved = await db.explanationsDao.watchByItem(item.itemId).first;
      expect(saved!.meaning, 'まさにその通り');
      expect(saved.examples.single.ja, 'その通り。');
    });
  });

  test('外部キー制約が有効（存在しない item への学習状態は作れない）', () async {
    expect(
      () => db.into(db.reviewStates).insert(
            ReviewStatesCompanion.insert(
              reviewStateId: 'r1',
              itemId: 'missing',
              status: ReviewStatus.notReviewed,
              createdAt: clock,
              updatedAt: clock,
            ),
          ),
      throwsA(isA<SqliteException>()),
    );
  });
}
