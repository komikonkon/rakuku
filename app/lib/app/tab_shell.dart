import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 下部タブ（モック S02: 一覧 / 復習 / 設定）。
class TabShell extends StatelessWidget {
  const TabShell({required this.shell, super.key});

  final StatefulNavigationShell shell;

  void _select(int index) => shell.goBranch(
        index,
        // 選択中のタブをもう一度押したら、そのタブの最初の画面に戻す
        initialLocation: index == shell.currentIndex,
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // 一覧以外のタブで戻る操作をしたら、アプリを閉じずに一覧タブへ戻す
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      // Scaffold で包まない：各タブの画面（Scaffold）を外側の土台にして、
      // 「保存しました」等のスナックバーをタブの画面の中に出す（＋ボタンが自動で上に逃げる）。
      // 外側を Scaffold にすると、スナックバーがタブバーの上に重なり ＋ ボタンを覆ってしまう。
      child: Material(
        color: AppColors.surface,
        child: Column(
          children: [
            // 画面下端の余白（ジェスチャーバー分）はタブバーが受け持つので、タブの画面からは外す
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: shell,
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: BottomNavigationBar(
                currentIndex: shell.currentIndex,
                onTap: _select,
                items: const [
                  BottomNavigationBarItem(
                    icon: Icon(Icons.menu_book_outlined),
                    activeIcon: Icon(Icons.menu_book),
                    label: '一覧',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.edit_note_outlined),
                    activeIcon: Icon(Icons.edit_note),
                    label: '復習',
                  ),
                  BottomNavigationBarItem(
                    icon: Icon(Icons.settings_outlined),
                    activeIcon: Icon(Icons.settings),
                    label: '設定',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
