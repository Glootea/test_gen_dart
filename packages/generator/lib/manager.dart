import 'dart:convert';
import 'dart:typed_data';

import 'package:yx_state/yx_state.dart';
import 'package:path/path.dart' as p;

import 'editor.dart';

abstract interface class GeneratorIO<F extends Object> {
  Future<bool> confirm();
  Future<Map<String, F>> pick(bool folder);
  Future<String> read(F file);
  Future<Json> open(String text, String name);
  Future<void> validate(String text);
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, F> files,
  );
  Future<bool> save(String name, Uint8List bytes);
}

typedef GeneratorState = ({
  bool busy,
  String? error,
  Draft? draft,
  String? selected,
  List<String> configs,
  List<String> imagePaths,
  Map<String, bool> flags,
  Map<String, String> values,
  Map<String, Uint8List> output,
});

final class GeneratorManager<F extends Object>
    extends StateManager<GeneratorState> {
  final GeneratorIO<F> io;
  GeneratorManager(this.io)
    : super((
        busy: false,
        error: null,
        draft: null,
        selected: null,
        configs: const [],
        imagePaths: const [],
        flags: const {},
        values: const {},
        output: const {},
      ));
  static const options = [
    (
      'both',
      'Две версии',
      'Скачать задания и отдельную копию с ответами (‑ans.pdf).',
    ),
    (
      'showAnswer',
      'Показать ответы',
      'Добавить ответы всех вариантов в конец PDF. Номера заданий и ответов работают как ссылки.',
    ),
    ('ansTable', 'Бланк ответов', 'Оставить пустые ячейки для записи ответов.'),
    ('showLink', 'Ссылки на задания', 'Печатать ссылки из конфигурации.'),
    (
      'numberBaseSubscripts',
      'Индексы и степени',
      'Показывать основание системы счисления снизу, степень сверху.',
    ),
    (
      'noConsecutiveRepeats',
      'Без повторов подряд',
      'Исключить одинаковые задания в соседних вариантах.',
    ),
    (
      'isMultipage',
      'С новой страницы',
      'Начинать каждый вариант на новом листе и разрешить переносы.',
    ),
    ('limit', 'Ограничить объём', 'Можно указать долю страницы, например 0,5.'),
  ];

  GeneratorState _snapshot({bool busy = false, String? error}) => (
    busy: busy,
    error: error,
    draft: _draft,
    selected: _selected,
    configs: _configs,
    imagePaths: _imagePaths,
    flags: _flags,
    values: _values,
    output: _output,
  );
  Map<String, F> _files = {};
  List<String> _configs = [];
  Draft? _draft;
  String? _selected;

  bool _dirty = false;
  Map<String, Uint8List> _output = {};
  Map<String, bool> _flags = {};
  Map<String, String> _values = {};
  List<String> _imagePaths = [];

  Future<bool> _canReplace() async => !_dirty || await io.confirm();
  Future<void> edit(void Function() change) => handle((emit) async {
    change();
    _dirty = true;
    _output = {};
    emit(_snapshot());
  });

  Future<void> _run(Future<void> Function() action) => handle((emit) async {
    emit(_snapshot(busy: true));
    try {
      await action();
      emit(_snapshot());
    } catch (e) {
      emit(_snapshot(error: e is FormatException ? e.message : e.toString()));
    }
  });
  Future<void> pick(bool folder) => importFiles(() => io.pick(folder));
  Future<void> importFiles(Future<Map<String, F>> Function() read) =>
      _run(() async => _importFiles(await read()));
  bool _isImage(String path) => RegExp(
    r'\.(png|jpe?g|svg|webp|gif|bmp|tiff?)$',
    caseSensitive: false,
  ).hasMatch(path);

  void _refreshImages() {
    final base = p.posix.dirname(_selected ?? _filename);
    _imagePaths = [
      for (final entry in _files.entries)
        if (_isImage(entry.key)) p.posix.relative(entry.key, from: base),
    ]..sort();
  }

  Future<void> _importFiles(Map<String, F> picked) async {
    if (isClosed || picked.isEmpty) return;
    final paths =
        picked.keys.where((s) => s.toLowerCase().endsWith('.json')).toList()
          ..sort();
    if (paths.isNotEmpty) {
      if (!await _canReplace()) return;
      _files = Map.of(picked);
      _configs = paths;
      await _load(paths.first);
      return;
    }
    final base = p.posix.dirname(_selected ?? _filename);
    final images = <String, F>{
      for (final entry in picked.entries)
        if (_isImage(entry.key))
          p.posix.normalize(p.posix.join(base, entry.key)): entry.value,
    };
    if (images.isEmpty) {
      throw const FormatException('Добавьте JSON или изображения.');
    }
    if (_draft == null) await _create();
    _files.addAll(images);
    _output = {};
    _refreshImages();
  }

  Future<void> _load(String path) async {
    _dirty = false;
    _selected = path;
    _refreshImages();
    _draft = null;
    _output = {};
    await _openDraft(await io.read(_files[path]!));
  }

  Future<void> create() => _run(_create);

  Future<void> _create() async {
    if (!await _canReplace()) return;
    _dirty = false;
    _files = {};
    _configs = [];
    _imagePaths = [];
    _selected = null;

    _output = {};
    await _openDraft(
      jsonEncode({
        'variantCount': 1,
        'blocks': [newBlock()],
      }),
    );
  }

  String get _filename => p.posix.basename(_selected ?? 'test.json');

  Future<void> _openDraft(String json) async {
    if (isClosed) return;
    final result = await io.open(
      json,
      p.posix.basenameWithoutExtension(_filename),
    );
    _draft = Draft.fromWorker(result['data']);
    _flags = Map<String, bool>.from(result['flags']);
    _values = Map<String, String>.from(result['values']);
  }

  String _configuration() {
    final options = <String, Object?>{..._flags}..remove('limit');
    for (final e in _values.entries) {
      if (e.key == 'maxPagesPerVariant' && !_flags['limit']!) {
        options[e.key] = null;
        continue;
      }
      final value = e.value.replaceAll(',', '.');
      options[e.key] =
          switch (e.key) {
            'fontSize' || 'maxPagesPerVariant' => double.tryParse(value),
            _ => int.tryParse(value),
          } ??
          (throw FormatException('Проверьте поле «${labels[e.key]}».'));
    }
    return _draft!.export(options);
  }

  Future<void> generate() => _run(() async {
    _output = {};
    _output = await io.pdf(_selected ?? _filename, _configuration(), _files);
    for (final name in _output.keys) {
      if (isClosed || !await io.save(name, _output[name]!)) break;
    }
  });

  static const labels = {
    'variantCount': 'Варианты',
    'initialSeed': 'Seed',
    'fontSize': 'Шрифт, пт',
    'col': 'Ответов в строке',
    'maxPagesPerVariant': 'Страниц на вариант',
  };
  Future<void> updateValue(String name, String value) =>
      edit(() => _values = {..._values, name: value});

  Future<void> updateFlag(String name, bool value) =>
      edit(() => _flags = {..._flags, name: value});

  Future<void> select(String? path) => _run(() async {
    if (path != null && path != _selected && await _canReplace()) {
      await _load(path);
    }
  });
  Future<void> exportJson() => _run(() async {
    final text = _configuration();
    await io.validate(text);
    if (!isClosed && await io.save(_filename, utf8.encode(text))) {
      _dirty = false;
    }
  });
  Future<void> saveAgain(String name) => _run(() async {
    await io.save(name, _output[name]!);
  });
}
