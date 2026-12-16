import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rakuku/app/app.dart';
import 'package:rakuku/data/local/app_database.dart';
import 'package:rakuku/data/local/database_provider.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    // ウィジェットテストで stream の後始末のタイマーが残らないよう同期的に閉じる。
    db = AppDatabase(
      executor: DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });

  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const RakukuApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addItem(WidgetTester tester, String text) async {
    await tester.tap(find.byTooltip('アイテムを追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
  }

  testWidgets('ホーム: 空の一覧と UI 確認モードの案内が出る', (tester) async {
    await pumpApp(tester);

    expect(find.text('マイ単語帳'), findsOneWidget);
    expect(find.textContaining('Supabase 未設定'), findsOneWidget);
    expect(find.textContaining('まだアイテムがありません'), findsOneWidget);
  });

  testWidgets('復習へ進んで戻るとホームに戻る', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('復習へ'));
    await tester.pumpAndSettle();
    expect(find.text('復習を始める'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('マイ単語帳'), findsOneWidget);
  });

  testWidgets('追加した表現が一覧に出て、ブックマークで絞り込める', (tester) async {
    await pumpApp(tester);

    await addItem(tester, '  break   the ice ');
    expect(find.text('break the ice'), findsOneWidget);
    expect(find.text('未復習'), findsOneWidget);
    expect(find.text('フレーズ'), findsOneWidget);

    await addItem(tester, 'serendipity');
    expect(find.text('serendipity'), findsOneWidget);
    expect(find.text('単語'), findsOneWidget);

    // serendipity（新しい方＝先頭）をブックマーク
    await tester.tap(find.byTooltip('ブックマークする').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマーク'));
    await tester.pumpAndSettle();

    expect(find.text('serendipity'), findsOneWidget);
    expect(find.text('break the ice'), findsNothing);
  });

  testWidgets('詳細から削除するとホームに戻り、一覧から消える', (tester) async {
    await pumpApp(tester);
    await addItem(tester, 'call it a day');

    await tester.tap(find.text('call it a day'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AI 解説はまだありません'), findsOneWidget);

    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '削除'));
    await tester.pumpAndSettle();

    expect(find.text('マイ単語帳'), findsOneWidget);
    expect(find.text('call it a day'), findsNothing);
    // 行は墓石として残っている
    final rows = await db.select(db.items).get();
    expect(rows.single.deletedAt, isNotNull);
  });
}
