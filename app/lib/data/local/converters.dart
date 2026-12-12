import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/enums.dart';
import '../../domain/models/example_sentence.dart';

/// 列挙型 ⇔ サーバと同じ文字列（`wire`）。
class WireEnumConverter<T extends WireEnum> extends TypeConverter<T, String> {
  const WireEnumConverter(this.values);

  final List<T> values;

  @override
  T fromSql(String fromDb) => enumFromWire(values, fromDb);

  @override
  String toSql(T value) => value.wire;
}

/// 例文リスト ⇔ JSON 文字列（サーバ側は jsonb）。
class ExampleListConverter
    extends TypeConverter<List<ExampleSentence>, String> {
  const ExampleListConverter();

  @override
  List<ExampleSentence> fromSql(String fromDb) => (jsonDecode(fromDb) as List)
      .map((e) => ExampleSentence.fromJson(e as Map<String, dynamic>))
      .toList();

  @override
  String toSql(List<ExampleSentence> value) =>
      jsonEncode(value.map((e) => e.toJson()).toList());
}
