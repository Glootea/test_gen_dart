@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:squadron/squadron.dart' show WorkerException;
import 'package:test/test.dart';
import 'package:generator/editor.dart';
import 'package:test_gen_web/generation.dart';
import 'package:web/web.dart' as web;

void main() {
  // Squadron resolves worker URLs relative to the document, under test/ here.
  web.window.history.replaceState(null, '', '../');
  test('Валидация корректного JSON завершается без передачи отчёта', () async {
    final worker = GenerationWorker();
    addTearDown(worker.terminate);
    await worker.validate('{"blocks":[{"count":1,"questions":["Вопрос"]}]}');
  });

  test('Все типы JSON проходят через воркер и экспорт без потерь', () async {
    final worker = GenerationWorker();
    addTearDown(worker.terminate);
    // Metadata is preserved verbatim, unlike the editor's question shorthand.
    const text = '''{
      "blocks": [{"count": 1, "questions": [{"q": "Вопрос"}]}],
      "metadata": {
        "values": [null, true, false, "1", "", "Юникод 🌍", 0, -7, 1.0, -2.75],
        "nested": [{"emptyArray": [], "emptyObject": {}, "nullable": null}]
      }
    }''';
    final result = await worker.open(text, 'test');
    final draft = Draft.fromWorker(result['data']);
    final exported = draft.export({});
    final expected = jsonDecode(text) as Json;
    for (final actual in [draft.data, jsonDecode(exported) as Json]) {
      expect(actual, expected);
      final metadata = actual['metadata'] as Json;
      final values = metadata['values'] as List;
      expect(values, [
        isNull,
        isTrue,
        isFalse,
        isA<String>(),
        isA<String>(),
        isA<String>(),
        isA<int>(),
        isA<int>(),
        isA<double>(),
        isA<double>(),
      ]);
      final nested = (metadata['nested'] as List).single as Json;
      expect(nested['emptyArray'], isA<List>());
      expect(nested['emptyObject'], isA<Json>());
      expect(nested, containsPair('nullable', isNull));
    }
    await worker.validate(exported);
  });

  test('Типы чисел сохраняются после открытия и экспорта JSON', () async {
    final worker = GenerationWorker();
    addTearDown(worker.terminate);
    const text =
        '{"variantCount":2,"initialSeed":-1,"col":3,"fontSize":10.5,"maxPagesPerVariant":1.0,"both":true,"blocks":[{"count":1,"questions":["1"]}]}';
    final result = await worker.open(text, 'test');
    final draft = Draft.fromWorker(result['data']);
    final block = draft.data['blocks'][0];
    expect(block['count'], isA<int>());
    expect(block['questions'][0]['q'], '1');
    for (final key in ['variantCount', 'initialSeed', 'col']) {
      expect(draft.data[key], isA<int>(), reason: key);
    }
    expect(draft.data['fontSize'], 10.5);
    expect(draft.data['maxPagesPerVariant'], isA<double>());
    expect(draft.data['maxPagesPerVariant'], 1.0);
    expect(draft.data['both'], isTrue);
    await worker.validate(draft.export({}));
    for (final invalid in ['"1"', '1.5', 'true']) {
      await expectLater(
        worker.open(text.replaceFirst('"count":1', '"count":$invalid'), 'test'),
        throwsA(
          isA<WorkerException>().having(
            (e) => e.message,
            'message',
            contains('blocks[0].count'),
          ),
        ),
      );
    }
  });

  test('Воркер открывает JSON и создаёт PDF с изображением', () async {
    final worker = GenerationWorker();
    addTearDown(worker.terminate);
    const text =
        '{"variantCount":1,"blocks":[{"count":1,"questions":["Первый"],"images":["a.svg"]}]}';
    final data = await worker.open(text, 'a');
    expect(data['values']['variantCount'], '1');
    await expectLater(
      worker.validate('{"blocks":[]}'),
      throwsA(isA<WorkerException>()),
    );
    await worker.validate(text);
    final response = await web.window
        .fetch('assets/Tinos-Regular.ttf'.toJS)
        .toDart;
    final font = (await response.arrayBuffer().toDart).toDart.asUint8List();
    final exported = Draft.fromWorker(data['data']).export({});
    final result = await worker.pdf('dir/a.json', exported, {
      'dir/a.svg': web.File(
        [
          '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="4" height="4"/></svg>'
              .toJS,
        ].toJS,
        'a.svg',
      ),
    }, font);
    expect(String.fromCharCodes(result['a.pdf']!.take(5)), '%PDF-');
  });
}
