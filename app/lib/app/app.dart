import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/sync/sync_controller.dart';
import 'router.dart';
import 'theme.dart';

class RakukuApp extends ConsumerStatefulWidget {
  const RakukuApp({super.key});

  @override
  ConsumerState<RakukuApp> createState() => _RakukuAppState();
}

class _RakukuAppState extends ConsumerState<RakukuApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // 同期のきっかけ: 起動時・アプリに戻ってきた時（保存直後は ItemRepository が依頼する）。
    _lifecycle = AppLifecycleListener(onResume: _sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  void _sync() => ref.read(syncControllerProvider.notifier).sync();

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Rakuku',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      // 日本語アプリなのでロケールを ja 固定（漢字の字形を日本語で選ばせ、
      // 戻るボタン等の Material 標準文言も日本語にする）。
      locale: const Locale('ja', 'JP'),
      supportedLocales: const [Locale('ja', 'JP')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    );
  }
}
