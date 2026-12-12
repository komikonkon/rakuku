import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';
import 'daos/explanations_dao.dart';
import 'daos/items_dao.dart';
import 'daos/review_states_dao.dart';

/// アプリ全体で1つのローカル DB。テストでは overrideWithValue でインメモリ DB に差し替える。
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final itemsDaoProvider =
    Provider<ItemsDao>((ref) => ref.watch(appDatabaseProvider).itemsDao);

final reviewStatesDaoProvider = Provider<ReviewStatesDao>(
  (ref) => ref.watch(appDatabaseProvider).reviewStatesDao,
);

final explanationsDaoProvider = Provider<ExplanationsDao>(
  (ref) => ref.watch(appDatabaseProvider).explanationsDao,
);
