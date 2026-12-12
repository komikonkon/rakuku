/// サーバ（Postgres の CHECK 制約）と同じ文字列で保存・送受信する列挙型。
///
/// `wire` がDB・API上の値。Dart の名前（camelCase）とは分けて持つ。
abstract interface class WireEnum {
  String get wire;
}

/// アイテム種別（items.item_type）
enum ItemType implements WireEnum {
  word('word'),
  phrase('phrase');

  const ItemType(this.wire);
  @override
  final String wire;
}

/// 入力方法（items.input_method）
enum InputMethod implements WireEnum {
  share('share'),
  manual('manual'),
  voice('voice');

  const InputMethod(this.wire);
  @override
  final String wire;
}

/// AI解説の生成状態（items.gen_status）
enum GenStatus implements WireEnum {
  newItem('new'),
  generated('generated'),
  error('error');

  const GenStatus(this.wire);
  @override
  final String wire;
}

/// 学習状態（review_states.status）。状態遷移は docs/design/review-state-machine.md
enum ReviewStatus implements WireEnum {
  notReviewed('not_reviewed'),
  weak('weak'),
  vague('vague'),
  learned('learned');

  const ReviewStatus(this.wire);
  @override
  final String wire;
}

/// 音声の対象（audios.target）
enum AudioTarget implements WireEnum {
  expression('expression'),
  example('example');

  const AudioTarget(this.wire);
  @override
  final String wire;
}

/// `wire` 文字列から列挙値を引く。未知の値はサーバとの不整合なので例外にする。
T enumFromWire<T extends WireEnum>(List<T> values, String wire) {
  for (final v in values) {
    if (v.wire == wire) return v;
  }
  throw ArgumentError.value(wire, 'wire', 'Unknown value for $T');
}
