import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

class RakukuApp extends ConsumerWidget {
  const RakukuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
