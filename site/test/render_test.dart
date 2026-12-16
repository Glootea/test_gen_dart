@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:test_gen_core/test_gen_core.dart';
import 'package:test_gen_web/render.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Измерение страниц и обе версии PDF с SVG', () async {
    final report = ReportParser().parse(
      '''{"variantCount":1,"both":true,"maxPagesPerVariant":1,"blocks":[{"count":1,"questions":["Найдите площадь"],"images":[{"i":"1.svg","a":"16"}]}]}''',
      defaultName: 'report',
    );
    final files = await renderPdf(report, {
      '1.svg': utf8.encode(
        '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="4" height="4"/></svg>',
      ),
    }, await rootBundle.load('assets/Tinos-Regular.ttf'));
    expect(files.keys, ['report.pdf', 'report-ans.pdf']);
    for (final bytes in files.values) {
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });
}
