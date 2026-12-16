import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Env.isSupabaseConfigured) {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseAnonKey,
    );
    // 匿名スタート（要件 §5.6）は同期処理が行う（SyncRemote.ensureSignedIn）。
    // ここで待つとオフライン時に起動が通信タイムアウトまで止まるため、起動は待たせない。
  }

  runApp(const ProviderScope(child: RakukuApp()));
}
