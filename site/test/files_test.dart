@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:test_gen_web/files.dart';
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
}
