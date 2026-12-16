import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rakuku/data/local/app_database.dart';
import 'package:rakuku/data/sync/sync_service.dart';
import 'package:rakuku/domain/models/enums.dart';

import 'fake_remote.dart';

void main() {
  // 2台の端末を模すため、同じテスト内で DB を2つ開く（別々のインメモリ DB なので安全）。
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeServer server;
  late FakeRemote remote;
  late AppDatabase db;
  late SyncService sync;
  late DateTime deviceClock;

  AppDatabase openDb() => AppDatabase(
        executor: NativeDatabase.memory(),
        clock: () => deviceClock,
      );

  setUp(() {
    server = FakeServer();
    remote = FakeRemote(server);
    // 端末の時計はサーバより少し遅れている想定。
    deviceClock = DateTime.utc(2026, 12, 15, 9, 59);
    db = openDb();
    sync = SyncService(db, remote);
  });

  tearDown(() => db.close());

  Future<ItemRow> save(AppDatabase target, String text) =>
      target.itemsDao.createItem(
        sourceText: text,
        itemType: ItemType.phrase,
        inputMethod: InputMethod.manual,
      );

  Future<ItemRow> localItem(AppDatabase target, String id) =>
      (target.select(target.items)..where((t) => t.itemId.equals(id)))
          .getSingle();

  Map<String, dynamic> serverItem(String id, {Map<String, dynamic>? extra}) => {
        'item_id': id,
        'user_id': 'user-1',
        'collection_id': null,
        'source_text': 'from server $id',
        'item_type': 'phrase',
        'input_method': 'manual',
        'source_url': null,
        'source_app': null,
        'is_bookmarked': false,
        'gen_status': 'new',
        'deleted_at': null,
        ...?extra,
      };

  group('push', () {
    test('未 push の行を親 → 子の順に送り、user_id を入れ、updated_at はサーバ時刻にする', () async {
      final item = await save(db, 'break the ice');

      final report = await sync.sync();

      expect(report.pushed, 2);
      expect(remote.upserts.map((u) => u.$1), ['items', 'review_states']);
      final sentItem = remote.upserts.first.$2.single;
      expect(sentItem['user_id'], 'user-1');
      expect(sentItem['source_text'], 'break the ice');
      // updated_at は送らない（サーバが now() を入れる）
      expect(sentItem.containsKey('updated_at'), isFalse);

      final after = await localItem(db, item.itemId);
      expect(after.isDirty, isFalse);
      expect(after.userId, 'user-1');
      expect(
        after.updatedAt,
        DateTime.parse(server.row('items', item.itemId)!['updated_at']),
      );

      final state = await db.reviewStatesDao.findByItem(item.itemId);
      expect(state!.isDirty, isFalse);
      expect(
        server.row('review_states', state.reviewStateId)!['item_id'],
        item.itemId,
      );
    });

    test('未 push の行が無ければ何も送らない', () async {
      await save(db, 'a');
      await sync.sync();
      remote.upserts.clear();

      final report = await sync.sync();

      expect(report.pushed, 0);
      expect(remote.upserts, isEmpty);
    });

    test('送信中に端末で更新された行は未 push のまま残り、次回送られる', () async {
      final item = await save(db, 'hit the sack');
      remote.beforeUpsert = () async {
        remote.beforeUpsert = null;
        deviceClock = deviceClock.add(const Duration(minutes: 1));
        await db.itemsDao.setBookmarked(item.itemId, bookmarked: true);
      };

      await sync.sync();
      expect((await localItem(db, item.itemId)).isDirty, isTrue);
      expect(server.row('items', item.itemId)!['is_bookmarked'], isFalse);

      await sync.sync();
      expect((await localItem(db, item.itemId)).isDirty, isFalse);
      expect(server.row('items', item.itemId)!['is_bookmarked'], isTrue);
    });

    test('オフラインなら例外になり、未 push の行はそのまま残る', () async {
      final item = await save(db, 'offline');
      remote.online = false;

      await expectLater(sync.sync(), throwsStateError);
      expect((await localItem(db, item.itemId)).isDirty, isTrue);

      remote.online = true;
      await sync.sync();
      expect((await localItem(db, item.itemId)).isDirty, isFalse);
    });

    test('別ユーザーの行は送らない', () async {
      final item = await db.itemsDao.createItem(
        sourceText: 'someone else',
        itemType: ItemType.phrase,
        inputMethod: InputMethod.manual,
        userId: 'user-2',
      );

      await sync.sync();

      expect(server.row('items', item.itemId), isNull);
    });
  });

  group('pull', () {
    test('サーバの行（items / review_states / explanations）を取り込み、カーソルを保存する',
        () async {
      server.save('items', serverItem('i1'));
      server.save('review_states', {
        'review_state_id': 'r1',
        'item_id': 'i1',
        'user_id': 'user-1',
        'status': 'vague',
        'last_reviewed_at': '2026-12-14T08:00:00.000Z',
        'last_used_hint': true,
        'last_revealed': false,
        'last_correct': true,
        'review_count': 3,
      });
      server.save('explanations', {
        'explanation_id': 'e1',
        'item_id': 'i1',
        'meaning': '意味',
        'core_image': null,
        'nuance': null,
        'examples': [
          {'en': 'Hello.', 'ja': 'こんにちは。'},
        ],
        'model': 'test',
      });

      final report = await sync.sync();

      expect(report.pulled, 3);
      final item = await localItem(db, 'i1');
      expect(item.isDirty, isFalse);
      expect(item.sourceText, 'from server i1');
      final state = await db.reviewStatesDao.findByItem('i1');
      expect(state!.status, ReviewStatus.vague);
      expect(state.reviewCount, 3);
      expect(state.lastReviewedAt, DateTime.utc(2026, 12, 14, 8));
      final explanation = await db.explanationsDao.watchByItem('i1').first;
      expect(explanation!.examples.single.ja, 'こんにちは。');

      final cursors = await db.select(db.syncCursors).get();
      expect(
        {for (final c in cursors) c.syncTable: c.lastPulledAt},
        containsPair(
          'items',
          DateTime.parse(server.row('items', 'i1')!['updated_at']),
        ),
      );
    });

    test('2回目以降はカーソルから少し戻した位置以降だけを取り込む', () async {
      server.save('items', serverItem('old'));
      server.now = server.now.add(const Duration(minutes: 1));
      server.save('items', serverItem('mid'));
      await sync.sync();

      // updated_at がカーソル − 5秒 より前の行は取りに行かない
      // （updated_at を変えずに書き換えても届かない＝取りに行っていない証拠）
      server.table('items')['old']!['source_text'] = 'changed silently';
      server.save('items', serverItem('new'));

      final report = await sync.sync();

      // mid はカーソル付近なので重ねて取り直す（重複は上書きで吸収）
      expect(report.pulled, 2);
      expect((await localItem(db, 'new')).sourceText, 'from server new');
      expect((await localItem(db, 'old')).sourceText, 'from server old');
    });

    test('LWW: 端末の未 push の変更の方が新しければ端末を残す', () async {
      final item = await save(db, 'mine');
      await sync.sync();

      // サーバ側の変更（10:00:xx）より後に端末で変更（10:30）
      server.save(
        'items',
        {...server.row('items', item.itemId)!, 'source_text': 'theirs'},
      );
      deviceClock = DateTime.utc(2026, 12, 15, 10, 30);
      await db.itemsDao.setBookmarked(item.itemId, bookmarked: true);

      await sync.pullChanges();

      final local = await localItem(db, item.itemId);
      expect(local.isDirty, isTrue);
      expect(local.sourceText, 'mine');
      expect(local.isBookmarked, isTrue);
    });

    test('LWW: サーバの方が新しければ端末の未 push の変更を上書きする', () async {
      final item = await save(db, 'mine');
      await sync.sync();

      // 端末で変更（09:59）した後にサーバ側で変更（10:00:xx）
      await db.itemsDao.setBookmarked(item.itemId, bookmarked: true);
      server.save(
        'items',
        {...server.row('items', item.itemId)!, 'source_text': 'theirs'},
      );

      await sync.pullChanges();

      final local = await localItem(db, item.itemId);
      expect(local.isDirty, isFalse);
      expect(local.sourceText, 'theirs');
      expect(local.isBookmarked, isFalse);
    });

    test('墓石を取り込むと一覧から消える', () async {
      server.save('items', serverItem('i1'));
      await sync.sync();
      expect(await db.itemsDao.watchItems().first, hasLength(1));

      server.save(
        'items',
        serverItem('i1', extra: {'deleted_at': '2026-12-15T10:05:00.000Z'}),
      );
      await sync.sync();

      expect(await db.itemsDao.watchItems().first, isEmpty);
      expect((await localItem(db, 'i1')).deletedAt, isNotNull);
    });

    test('親アイテムが端末に無い行は飛ばし、カーソルをその手前で止める', () async {
      server.save('explanations', {
        'explanation_id': 'e-orphan',
        'item_id': 'not-yet',
        'meaning': 'x',
        'examples': <Object>[],
      });

      await sync.sync();
      expect(await db.select(db.explanations).get(), isEmpty);
      final cursor = await (db.select(db.syncCursors)
            ..where((t) => t.syncTable.equals('explanations')))
          .getSingleOrNull();
      expect(cursor, isNull);

      // 親が届けば、次回取り込まれる
      server.save('items', serverItem('not-yet'));
      await sync.sync();
      expect(await db.select(db.explanations).get(), hasLength(1));
    });

    test('件数が多いときはページに分けて取得する', () async {
      for (var i = 0; i < 7; i++) {
        server.save('items', serverItem('i$i'));
      }
      final paged = SyncService(db, remote, batchSize: 3);

      final pulled = await paged.pullChanges();

      expect(pulled, 7);
      expect(await db.itemsDao.watchItems().first, hasLength(7));
    });
  });

  test('2台の端末: 片方で保存・削除した結果がもう片方に届く', () async {
    final other = openDb();
    addTearDown(other.close);
    final otherSync = SyncService(other, remote);

    final item = await save(db, 'call it a day');
    await sync.sync();

    await otherSync.sync();
    final onOther = await other.itemsDao.watchItems().first;
    expect(onOther.single.sourceText, 'call it a day');
    expect(await other.reviewStatesDao.findByItem(item.itemId), isNotNull);

    deviceClock = deviceClock.add(const Duration(hours: 1));
    await other.itemsDao.softDelete(item.itemId);
    await otherSync.sync();
    expect(server.row('items', item.itemId)!['deleted_at'], isNotNull);

    await sync.sync();
    expect(await db.itemsDao.watchItems().first, isEmpty);
  });
}
