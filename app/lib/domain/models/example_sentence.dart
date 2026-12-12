/// AI解説の例文1件（explanations.examples の要素 `{en, ja}`）。
class ExampleSentence {
  const ExampleSentence({required this.en, required this.ja});

  factory ExampleSentence.fromJson(Map<String, dynamic> json) =>
      ExampleSentence(en: json['en'] as String, ja: json['ja'] as String);

  final String en;
  final String ja;

  Map<String, dynamic> toJson() => {'en': en, 'ja': ja};

  @override
  bool operator ==(Object other) =>
      other is ExampleSentence && other.en == en && other.ja == ja;

  @override
  int get hashCode => Object.hash(en, ja);
}
