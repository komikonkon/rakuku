import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rakuku/data/local/app_database.dart';
import 'package:rakuku/data/repositories/item_repository.dart';
import 'package:rakuku/domain/models/enums.dart';

void main() {
  late AppDatabase db;
  late ItemRepository repo;
  late int changes;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    changes = 0;
    repo = ItemRepository(db.itemsDao, onLocalChange: () => changes++);
  });

  tearDown(() => db.close());

  test('空白を整えて保存し、空白の有無で単語／フレーズを決める', () async {
    final phrase = await repo.add('  take   it easy\n');
    final word = await repo.add('serendipity');

    expect(phrase.sourceText, 'take it easy');
    expect(phrase.itemType, ItemType.phrase);
    expect(phrase.inputMethod, InputMethod.manual);
    expect(word.itemType, ItemType.word);
  });

  test('空文字は保存しない', () async {
    await expectLater(repo.add('   '), throwsArgumentError);
    expect(changes, 0);
  });

  test('書き込みのたびに同期を依頼する', () async {
    final item = await repo.add('a');
    await repo.setBookmarked(item.itemId, bookmarked: true);
    await repo.delete(item.itemId);

    expect(changes, 3);
  });

  test('一覧は学習状態つきで、削除した行は出ない', () async {
    final a = await repo.add('a');
    await repo.add('b');
    await repo.delete(a.itemId);

    final list = await repo.watchList().first;

    expect(list.map((e) => e.item.sourceText), ['b']);
    expect(list.single.status, ReviewStatus.notReviewed);
  });
}
