import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// 新しい ID（UUIDv7）。オフラインでも端末で採番できるよう、ID は常にクライアント生成。
/// 設計: docs/er-diagram.md「PK・命名規約」
String newId() => _uuid.v7();
