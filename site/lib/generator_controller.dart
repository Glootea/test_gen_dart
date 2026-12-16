import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:squadron/squadron.dart' show WorkerException;
import 'package:path/path.dart' as p;
import 'package:web/web.dart' as web;

import 'drop.dart';
import 'editor.dart';
import 'files.dart';
import 'generation.dart';

final class GeneratorController() extends ChangeNotifier {
  final _worker = GenerationWorker();
  Map<String, web.File> _files = {};
  List<String> configs = [];
  Draft? draft;
  String? selected, error;
  bool busy = false;
  bool _dirty = false;
  Map<String, Uint8List> output = {};
  Map<String, bool> flags = {};
  Map<String, String> values = {};
  List<String> imagePaths = [];
  bool _disposed = false;

  bool _canReplace() =>
      !_dirty ||
      web.window.confirm(
        'Изменения не сохранены в JSON. Заменить текущий тест?',
      );

  void edited() {
    _dirty = true;
    error = null;
    output = {};
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy || _disposed) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      error = switch (e) {
        FormatException() => e.message,
        WorkerException() => e.message.replaceFirst('FormatException: ', ''),
        _ => e.toString(),
      };
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> pick(bool folder) =>
      _run(() async => _importFiles(await pickFiles(folder)));

  bool _isImage(String path, web.File file) =>
      file.type.startsWith('image/') ||
      RegExp(
        r'\.(png|jpe?g|svg|webp|gif|bmp|tiff?)$',
        caseSensitive: false,
      ).hasMatch(path);

  void _refreshImages() {
    final base = p.posix.dirname(selected ?? _filename);
    imagePaths = [
      for (final entry in _files.entries)
        if (_isImage(entry.key, entry.value))
          p.posix.relative(entry.key, from: base),
    ]..sort();
  }

  Future<void> _importFiles(InputFiles picked) async {
    if (_disposed || picked.isEmpty) return;
    final paths =
        picked.keys.where((s) => s.toLowerCase().endsWith('.json')).toList()
          ..sort();
    if (paths.isNotEmpty) {
      if (!_canReplace()) return;
      _files = picked;
      configs = paths;
      await _load(paths.first);
      return;
    }
    final base = p.posix.dirname(selected ?? _filename);
    final images = <String, web.File>{
      for (final entry in picked.entries)
        if (_isImage(entry.key, entry.value))
          p.posix.normalize(p.posix.join(base, entry.key)): entry.value,
    };
    if (images.isEmpty) {
      throw const FormatException('Добавьте JSON или изображения.');
    }
    if (draft == null) await _create();
    _files.addAll(images);
    output = {};
    _refreshImages();
  }

  Future<void> _load(String path) async {
    _dirty = false;
    selected = path;
    _refreshImages();
    draft = null;
    output = {};
    await _openDraft((await _files[path]!.text().toDart).toDart);
  }

  Future<void> create() => _run(_create);

  Future<void> _create() async {
    if (!_canReplace()) return;
    _dirty = false;
    _files = {};
    configs = [];
    imagePaths = [];
    selected = null;
    error = null;
    output = {};
    await _openDraft(
      jsonEncode({
        'variantCount': 1,
        'blocks': [newBlock()],
      }),
    );
  }

  String get _filename => p.posix.basename(selected ?? 'test.json');

  Future<void> _openDraft(String json) async {
    if (_disposed) return;
    final result = await _worker.open(
      json,
      p.posix.basenameWithoutExtension(_filename),
    );
    draft = Draft.fromWorker(result['data']);
    flags = Map<String, bool>.from(result['flags']);
    values = Map<String, String>.from(result['values']);
  }

  String _configuration() {
    final options = <String, Object?>{...flags}..remove('limit');
    for (final e in values.entries) {
      if (e.key == 'maxPagesPerVariant' && !flags['limit']!) {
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
    return draft!.export(options);
  }

  Future<void> generate() => _run(() async {
    output = {};
    final font = await rootBundle.load('assets/Tinos-Regular.ttf');
    if (_disposed) return;
    output = await _worker.pdf(
      selected ?? _filename,
      _configuration(),
      _files,
      Uint8List.sublistView(font),
    );
    if (!_disposed) output.forEach(download);
  });

  static const labels = {
    'variantCount': 'Варианты',
    'initialSeed': 'Seed',
    'fontSize': 'Шрифт, пт',
    'col': 'Ответов в строке',
    'maxPagesPerVariant': 'Страниц на вариант',
  };
  void updateValue(String name, String value) {
    values[name] = value;
    edited();
  }

  void updateFlag(String name, bool value) {
    flags[name] = value;
    edited();
  }

  void select(String? path) {
    if (path != null && path != selected && _canReplace()) {
      _run(() => _load(path));
    }
  }

  Future<void> drop(web.DataTransfer transfer) =>
      _run(() async => _importFiles(await droppedFiles(transfer)));
  Future<void> exportJson() => _run(() async {
    final text = _configuration();
    await _worker.validate(text);
    if (_disposed) return;
    download(
      _filename,
      utf8.encode(text),
      mime: 'application/json;charset=utf-8',
    );
    _dirty = false;
  });
  void saveAgain(String name) => download(name, output[name]!);

  @override
  void dispose() {
    _disposed = true;
    _worker.terminate();
    super.dispose();
  }
}
