import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rakuku/app/app.dart';

void main() {
  testWidgets('ホーム画面が表示される（Supabase 未設定の UI 確認モード）',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: RakukuApp()));
    await tester.pumpAndSettle();

    expect(find.text('マイ単語帳'), findsOneWidget);
    expect(find.textContaining('Supabase 未設定'), findsOneWidget);
  });

  testWidgets('復習へ進んで戻るとホームに戻る', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: RakukuApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('復習へ'));
    await tester.pumpAndSettle();
    expect(find.text('復習を始める'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('マイ単語帳'), findsOneWidget);
  });
}
