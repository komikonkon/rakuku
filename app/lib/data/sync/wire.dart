import 'package:drift/drift.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/example_sentence.dart';
import '../local/app_database.dart';

// 端末の行 ⇔ サーバの行（PostgREST の JSON）の変換。
//
// push では updated_at を送らない。サーバが insert 時は既定値 now()、
// update 時はトリガで now() を入れるので、updated_at は常にサーバ時刻になる。
// 端末の時刻を送ると、オフラインで作った古い時刻の行が他端末の差分 pull
// （updated_at >= カーソル）から漏れてしまうため。

String _ts(DateTime value) => value.toUtc().toIso8601String();
String? _tsOrNull(DateTime? value) => value == null ? null : _ts(value);

/// サーバの timestamptz 文字列 → UTC の DateTime。
DateTime parseTs(Object? value) => DateTime.parse(value! as String).toUtc();
DateTime? _parseTsOrNull(Object? value) =>
    value == null ? null : parseTs(value);

// ---- push（端末 → サーバ）----

Map<String, dynamic> collectionToWire(CollectionRow r, String userId) => {
      'collection_id': r.collectionId,
      'user_id': userId,
      'name': r.name,
      'created_at': _ts(r.createdAt),
      'deleted_at': _tsOrNull(r.deletedAt),
    };

Map<String, dynamic> itemToWire(ItemRow r, String userId) => {
      'item_id': r.itemId,
      'user_id': userId,
      'collection_id': r.collectionId,
      'source_text': r.sourceText,
      'item_type': r.itemType.wire,
      'input_method': r.inputMethod.wire,
      'source_url': r.sourceUrl,
      'source_app': r.sourceApp,
      'is_bookmarked': r.isBookmarked,
      'gen_status': r.genStatus.wire,
      'created_at': _ts(r.createdAt),
      'deleted_at': _tsOrNull(r.deletedAt),
    };

Map<String, dynamic> reviewStateToWire(ReviewStateRow r, String userId) => {
      'review_state_id': r.reviewStateId,
      'item_id': r.itemId,
      'user_id': userId,
      'status': r.status.wire,
      'last_reviewed_at': _tsOrNull(r.lastReviewedAt),
      'last_used_hint': r.lastUsedHint,
      'last_revealed': r.lastRevealed,
      'last_correct': r.lastCorrect,
      'review_count': r.reviewCount,
      'created_at': _ts(r.createdAt),
    };

// ---- pull（サーバ → 端末）。取り込んだ行は「未 push の変更なし」----

CollectionsCompanion collectionFromWire(Map<String, dynamic> m) =>
    CollectionsCompanion.insert(
      collectionId: m['collection_id'] as String,
      userId: Value(m['user_id'] as String?),
      name: m['name'] as String,
      createdAt: parseTs(m['created_at']),
      updatedAt: parseTs(m['updated_at']),
      deletedAt: Value(_parseTsOrNull(m['deleted_at'])),
      isDirty: const Value(false),
    );

ItemsCompanion itemFromWire(Map<String, dynamic> m) => ItemsCompanion.insert(
      itemId: m['item_id'] as String,
      userId: Value(m['user_id'] as String?),
      collectionId: Value(m['collection_id'] as String?),
      sourceText: m['source_text'] as String,
      itemType: enumFromWire(ItemType.values, m['item_type'] as String),
      inputMethod:
          enumFromWire(InputMethod.values, m['input_method'] as String),
      sourceUrl: Value(m['source_url'] as String?),
      sourceApp: Value(m['source_app'] as String?),
      isBookmarked: Value(m['is_bookmarked'] as bool),
      genStatus: enumFromWire(GenStatus.values, m['gen_status'] as String),
      createdAt: parseTs(m['created_at']),
      updatedAt: parseTs(m['updated_at']),
      deletedAt: Value(_parseTsOrNull(m['deleted_at'])),
      isDirty: const Value(false),
    );

ReviewStatesCompanion reviewStateFromWire(Map<String, dynamic> m) =>
    ReviewStatesCompanion.insert(
      reviewStateId: m['review_state_id'] as String,
      itemId: m['item_id'] as String,
      userId: Value(m['user_id'] as String?),
      status: enumFromWire(ReviewStatus.values, m['status'] as String),
      lastReviewedAt: Value(_parseTsOrNull(m['last_reviewed_at'])),
      lastUsedHint: Value(m['last_used_hint'] as bool?),
      lastRevealed: Value(m['last_revealed'] as bool?),
      lastCorrect: Value(m['last_correct'] as bool?),
      reviewCount: Value(m['review_count'] as int),
      createdAt: parseTs(m['created_at']),
      updatedAt: parseTs(m['updated_at']),
      isDirty: const Value(false),
    );

ExplanationsCompanion explanationFromWire(Map<String, dynamic> m) =>
    ExplanationsCompanion.insert(
      explanationId: m['explanation_id'] as String,
      itemId: m['item_id'] as String,
      meaning: Value(m['meaning'] as String?),
      coreImage: Value(m['core_image'] as String?),
      nuance: Value(m['nuance'] as String?),
      examples: Value([
        for (final e in (m['examples'] as List? ?? const []))
          ExampleSentence.fromJson(Map<String, dynamic>.from(e as Map)),
      ]),
      model: Value(m['model'] as String?),
      createdAt: parseTs(m['created_at']),
      updatedAt: parseTs(m['updated_at']),
    );
