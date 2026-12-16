import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/add/add_item_screen.dart';
import '../features/detail/item_detail_screen.dart';
import '../features/home/home_screen.dart';
import '../features/review/review_config_screen.dart';
import '../features/review/review_result_screen.dart';
import '../features/review/review_session_screen.dart';
import '../features/settings/settings_screen.dart';
import 'tab_shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// アプリのルーター（画面一覧 docs/screen-list.md・モック prototype/index.html に対応）。
///
/// - 下部タブ（一覧 / 復習 / 設定）＝ S02 / S06 / S09。タブごとに画面の状態を保つ。
/// - 詳細・追加・復習セッション・結果はタブバーを隠して全画面で出す（モックどおり）。
///   これらは各タブの子ルートとして置き、`parentNavigatorKey` でタブの外に重ねる。
///   子ルートにしておくと `goNamed` でも親（タブ）がスタックに残り、戻る操作で戻れる。
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => TabShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                name: 'home',
                builder: (context, state) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'items/:id',
                    name: 'itemDetail',
                    parentNavigatorKey: _rootKey,
                    builder: (context, state) =>
                        ItemDetailScreen(itemId: state.pathParameters['id']!),
                  ),
                  GoRoute(
                    path: 'add',
                    name: 'add',
                    parentNavigatorKey: _rootKey,
                    // S04/S05 はモーダル（✕ で閉じる）
                    pageBuilder: (context, state) => const MaterialPage(
                      fullscreenDialog: true,
                      child: AddItemScreen(),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/review',
                name: 'reviewConfig',
                builder: (context, state) => const ReviewConfigScreen(),
                routes: [
                  GoRoute(
                    path: 'session',
                    name: 'reviewSession',
                    parentNavigatorKey: _rootKey,
                    builder: (context, state) => const ReviewSessionScreen(),
                  ),
                  GoRoute(
                    path: 'result',
                    name: 'reviewResult',
                    parentNavigatorKey: _rootKey,
                    builder: (context, state) => const ReviewResultScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                name: 'settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
