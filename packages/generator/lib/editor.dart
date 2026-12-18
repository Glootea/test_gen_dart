import 'dart:convert';

typedef Json = Map<String, dynamic>;

Json newBlock() => <String, dynamic>{
  'count': 1,
  'questions': <dynamic>[
    <String, dynamic>{'q': ''},
  ],
};

final class Draft._(final Json data, final Map<Json, String> shorthand) {
  factory Draft.fromWorker(Map root) {
    // Squadron restores nested JSON objects as Map<dynamic, dynamic>.
    dynamic restore(dynamic value) => switch (value) {
      Map() => value.map<String, dynamic>((k, v) => MapEntry(k, restore(v))),
      List() => value.map(restore).toList(),
      BigInt() => value.toInt(),
      _ => value,
    };
    final Json data = restore(root);
    final shorthand = <Json, String>{};
    void normalizeSolution(Json item) {
      for (final key in ['a', 'l']) {
        if (item[key] == null) item.remove(key);
      }
    }

    for (final Json block in data['blocks']) {
      void normalize(List items, String field) {
        for (final (i, item) in items.indexed) {
          if (item is String) {
            items[i] = <String, dynamic>{field: item};
            shorthand[items[i]] = field;
          } else {
            normalizeSolution(item);
          }
        }
      }

      normalize(block['questions'], 'q');
      final images = block['images'];
      if (images is List) normalize(images, 'i');
      if (images is Json) {
        final answers = images['answers'] ??= <String, dynamic>{};
        for (final key in answers.keys) {
          if (answers[key] is String) {
            answers[key] = <String, dynamic>{'a': answers[key]};
            shorthand[answers[key]] = 'a';
          } else {
            normalizeSolution(answers[key]);
          }
        }
      }
      if (images == null) block.remove('images');
    }
    return Draft._(data, shorthand);
  }

  String export(Json options) {
    final root = <String, dynamic>{...data, ...options}
      ..removeWhere((k, v) => v == null);
    // Preserve shorthand answers, which the Typst renderer treats separately.
    Object? encode(Object? value) {
      if (value is List) return value.map(encode).toList();
      if (value is Json) {
        final key = shorthand[value];
        if (key != null && value.length == 1 && value[key] is String) {
          return value[key];
        }
        return value.map((k, v) => MapEntry(k, encode(v)));
      }
      if (value is num && !value.isFinite) {
        throw const FormatException('Введите конечное число.');
      }
      return value;
    }

    return const JsonEncoder.withIndent('  ').convert(encode(root));
  }
}
