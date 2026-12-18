import 'dart:js_interop';
import 'dart:typed_data';

import 'package:generator/manager.dart';
import 'package:squadron/squadron.dart' show WorkerException;
import 'package:web/web.dart' as web;

import 'files.dart';
import 'generation.dart';

final class BrowserIO implements GeneratorIO<web.File> {
  final worker = GenerationWorker();
  @override
  Future<bool> confirm() async => web.window.confirm(
    'Изменения не сохранены в JSON. Заменить текущий тест?',
  );
  @override
  Future<Map<String, web.File>> pick(bool folder) => pickFiles(folder);
  @override
  Future<String> read(web.File file) async => (await file.text().toDart).toDart;
  Future<T> _result<T>(Future<T> task) async {
    try {
      return await task;
    } on WorkerException catch (e) {
      throw FormatException(e.message.replaceFirst('FormatException: ', ''));
    }
  }

  @override
  Future<Map<String, dynamic>> open(String text, String name) =>
      _result(worker.open(text, name));
  @override
  Future<void> validate(String text) => _result(worker.validate(text));
  @override
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, web.File> files,
  ) async {
    final response = await web.window
        .fetch('assets/Tinos-Regular.ttf'.toJS)
        .toDart;
    if (!response.ok) {
      throw const FormatException('Не удалось загрузить шрифт Tinos.');
    }
    final font = (await response.arrayBuffer().toDart).toDart.asUint8List();
    return _result(worker.pdf(path, text, files, font));
  }

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    download(
      name,
      bytes,
      mime: name.toLowerCase().endsWith('.json')
          ? 'application/json;charset=utf-8'
          : 'application/pdf',
    );
    return true;
  }
}
