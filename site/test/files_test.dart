@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:test_gen_web/files.dart';
import 'package:test_gen_web/drop.dart';
import 'package:web/web.dart' as web;

void main() {
  test('Вложенный JSON, чтение серии SVG', () async {
    final source = Source(
      'folder/sub/report.json',
      r'''{"variantCount":1,"both":true,"maxPagesPerVariant":1,"blocks":[{"count":1,"questions":["Найдите площадь"],"images":{"pattern":["/img/%d.svg"],"answers":{"1":"16"}}}]}''',
      {
        'folder/sub/img/1.svg': web.File(
          [
            '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="4" height="4"/></svg>'
                .toJS,
          ].toJS,
          '1.svg',
        ),
      },
    );
    final report = source.parse();
    final images = await source.readImages(report);
    expect(images.keys, ['img/1.svg']);
    expect(String.fromCharCodes(images.values.single), startsWith('<svg'));
  });

  test('Вложенные папки и несколько порций записей', () async {
    JSObject file(String path) =>
        {
              'isDirectory': false,
              'isFile': true,
              'fullPath': '/$path',
              'file': ((JSFunction done) => done.callAsFunction(
                null,
                web.File(<JSAny>[].toJS, path.split('/').last),
              )).toJS,
            }.jsify()
            as JSObject;
    web.FileSystemDirectoryEntry folder(List<JSObject> entries) {
      final items = entries.iterator;
      final reader = {
        'readEntries': ((JSFunction done) {
          done.callAsFunction(null, [if (items.moveNext()) items.current].toJS);
        }).toJS,
      }.jsify();
      return {'isDirectory': true, 'createReader': (() => reader).toJS}.jsify()
          as web.FileSystemDirectoryEntry;
    }

    final files = <String, web.File>{};
    await readFolder(
      folder([
        folder([file('dir/img/a.png')]),
        file('dir/test.json'),
      ]),
      files,
    );
    expect(files.keys, ['dir/img/a.png', 'dir/test.json']);
  });
}
