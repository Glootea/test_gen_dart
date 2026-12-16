import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'domain.dart';
import 'image_sequence.dart';

typedef _Map = Map<String, dynamic>;

Never _invalid(String path, String reason) =>
    throw FormatException('$path — $reason');

T _as<T>(Object? value, String path) =>
    value is T ? value : _invalid(path, 'ожидался тип $T');

extension on _Map {
  T field<T>(String key, String path, [T? fallback]) =>
      !containsKey(key) && fallback != null
      ? fallback
      : _as<T>(this[key], '$path.$key');

  int positive(String key, String path, [int? fallback]) {
    final n = field<int>(key, path, fallback);
    return n > 0 ? n : _invalid('$path.$key', 'нужно положительное число');
  }

  Solution solution(String path) =>
      (answer: field<String?>('a', path), link: field<String?>('l', path));
}

final class const ReportParser({
  final String directory = ".",
  final bool Function(String)? imageExists,
  // Editors can inspect the configuration before image files are available.
  final bool expandImageSequences = true,
}) {
  Report parse(
    String source, {
    required String defaultName,
    String? outputName,
    Map<String, Object?> overrides = const {},
  }) {
    final root = _as<_Map>(jsonDecode(source), r'$');
    for (final entry in overrides.entries) {
      if (entry.value == null) {
        root.remove(entry.key);
      } else {
        root[entry.key] = entry.value;
      }
    }
    final blocks = root.field<List>('blocks', r'$');
    if (blocks.isEmpty) _invalid('blocks', 'нет блоков');
    final limit = _positiveNumber(root, 'maxPagesPerVariant');
    return Report(
      name: _name(root, defaultName, outputName),
      maxPagesPerVariant: limit,
      fontSize: _positiveNumber(root, 'fontSize') ?? 10,
      variantCount: root.positive('variantCount', r'$', 15),
      initialSeed: root.field<int>('initialSeed', r'$', 0),
      numberBaseSubscripts: root.field<bool>(
        'numberBaseSubscripts',
        r'$',
        true,
      ),
      both: root.field<bool>('both', r'$', false),
      ansTable: root.field<bool>('ansTable', r'$', false),
      col: root.positive('col', r'$', 1),
      showAnswer: root.field<bool>('showAnswer', r'$', false),
      showLink: root.field<bool>('showLink', r'$', false),
      isMultipage: root.field<bool>('isMultipage', r'$', (limit ?? 0) > 1),
      noConsecutiveRepeats: root.field<bool>(
        'noConsecutiveRepeats',
        r'$',
        true,
      ),
      blocks: [for (final (i, b) in blocks.indexed) _block(b, 'blocks[$i]')],
    );
  }

  double? _positiveNumber(_Map root, String key) {
    if (!root.containsKey(key)) return null;
    final value = root.field<num>(key, r'$').toDouble();
    if (!value.isFinite || value <= 0) {
      _invalid(key, 'нужно положительное конечное число');
    }
    return value;
  }

  String _name(_Map root, String defaultName, String? outputName) {
    if (outputName == null && !root.containsKey('name')) return defaultName;
    final requested = outputName ?? root.field<String>('name', r'$');
    if (requested.trim().isEmpty ||
        RegExp(r'[\\\x00-\x1f]').hasMatch(requested)) {
      _invalid('name', 'укажите путь к результату');
    }
    if (requested.endsWith('/') ||
        (const bool.fromEnvironment('dart.library.io') &&
            Directory(requested).existsSync())) {
      return p.join(requested, defaultName);
    }
    final name = requested.replaceFirst(
      RegExp(r'\.(pdf|typ)$', caseSensitive: false),
      '',
    );
    if (name.endsWith('/') ||
        p.basename(name).trim().isEmpty ||
        ['.', '..'].contains(p.basename(name))) {
      _invalid('name', 'укажите имя файла');
    }
    return name;
  }

  QuestionBlock _block(Object? value, String path) {
    final block = _as<_Map>(value, path);
    final questions = block.field<List>('questions', path);
    final images = _images(block['images'], '$path.images');
    if (questions.isEmpty && images.isEmpty) _invalid(path, 'нет заданий');
    return QuestionBlock(block.positive('count', path), [
      for (final (i, q) in questions.indexed)
        switch (q) {
          String text => Prompt(text),
          _Map obj => Prompt(
            obj.field<String>('q', '$path.questions[$i]'),
            obj.solution('$path.questions[$i]'),
          ),
          _ => _invalid('$path.questions[$i]', 'ожидалась строка или объект'),
        },
    ], images);
  }

  List<String> _paths(Object? raw, String path) {
    final items = _as<List>(raw, path);
    if (items.isEmpty) _invalid(path, 'нет путей к изображениям');
    return [
      for (final (i, item) in items.indexed) _as<String>(item, '$path[$i]'),
    ];
  }

  List<Illustration> _images(Object? raw, String path) => switch (raw) {
    null => [],
    List items => [
      for (final (i, item) in items.indexed) _image(item, '$path[$i]'),
    ],
    _Map pattern => _expand(pattern, path),
    _ => _invalid(path, 'ожидался массив или шаблон'),
  };

  Illustration _image(Object? item, String path) {
    final value = item is _Map ? item['i'] : _as<String>(item, path);
    return Illustration(
      value is String ? [value] : _paths(value, '$path.i'),
      naturalSize: value is String,
      solution: item is _Map ? item.solution(path) : null,
    );
  }

  List<Illustration> _expand(_Map spec, String path) {
    final patterns = _paths(spec['pattern'], '$path.pattern');
    if (!patterns.any((path) => path.contains('%d'))) {
      _invalid('$path.pattern', 'хотя бы один путь должен содержать %d');
    }
    final groups = expandImageSequences
        ? ImageSequence(
            directory,
            imageExists,
          ).discover(patterns, '$path.pattern')
        : [patterns];
    final answers = spec.field<_Map>('answers', path, {});
    if (!expandImageSequences) {
      for (final entry in answers.entries) {
        if (entry.value is! String) {
          final field = '$path.answers.${entry.key}';
          _as<_Map>(entry.value, field).solution(field);
        }
      }
    }
    final widths = spec.field<List>(
      'relativeWidths',
      path,
      List.filled(patterns.length, 1),
    );
    if (widths.length < patterns.length) {
      _invalid('$path.relativeWidths', 'не хватает значений ширины');
    }
    final sizes = [
      for (final (i, w) in widths.indexed)
        _as<num>(w, '$path.relativeWidths[$i]'),
    ];
    final images = <Illustration>[];
    for (final (index, paths) in groups.indexed) {
      final key = '${index + 1}';
      final answer = answers[key];
      final solution = switch (answer) {
        null => null,
        String text => (answer: text, link: null),
        _Map obj => obj.solution('$path.answers.$key'),
        _ => _invalid('$path.answers.$key', 'ожидалась строка или объект'),
      };
      images.add(
        Illustration(
          paths,
          widths: sizes,
          solution: solution,
          structuredAnswer: answer is _Map,
        ),
      );
    }
    return images;
  }
}
