import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:web/web.dart' as web;

import 'drop.dart';
import 'editor.dart';
import 'files.dart';
import 'render.dart';

final class GeneratorController() extends ChangeNotifier {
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
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      error = e is FormatException ? e.message : e.toString();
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
    if (draft == null) create();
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
    _openDraft((await _files[path]!.text().toDart).toDart);
  }

  void create() {
    if (!_canReplace()) return;
    _dirty = false;
    _files = {};
    configs = [];
    imagePaths = [];
    selected = null;
    error = null;
    output = {};
    _openDraft(
      jsonEncode({
        'variantCount': 1,
        'blocks': [newBlock()],
      }),
    );
    notifyListeners();
  }

  String get _filename => p.posix.basename(selected ?? 'test.json');

  void _openDraft(String json) {
    draft = Draft(json, p.posix.basenameWithoutExtension(_filename));
    final r = draft!.settings;
    flags = {
      'both': r.both,
      'showAnswer': r.showAnswer,
      'ansTable': r.ansTable,
      'showLink': r.showLink,
      'numberBaseSubscripts': r.numberBaseSubscripts,
      'isMultipage': r.isMultipage,
      'noConsecutiveRepeats': r.noConsecutiveRepeats,
      'limit': r.maxPagesPerVariant != null,
    };
    values = {
      'variantCount': '${r.variantCount}',
      'initialSeed': '${r.initialSeed}',
      'fontSize': '${r.fontSize}',
      'col': '${r.col}',
      'maxPagesPerVariant': '${r.maxPagesPerVariant ?? 1}',
    };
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
    await WidgetsBinding.instance.endOfFrame;
    final source = Source(selected ?? _filename, _configuration(), _files);
    final report = source.parse();
    output = await renderPdf(report, await source.readImages(report));
    output.forEach(download);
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
    download(
      _filename,
      utf8.encode(_configuration()),
      mime: 'application/json;charset=utf-8',
    );
    _dirty = false;
  });
  void saveAgain(String name) => download(name, output[name]!);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
