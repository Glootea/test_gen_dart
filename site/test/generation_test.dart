@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:squadron/squadron.dart' show WorkerException;
import 'package:flutter_test/flutter_test.dart';
import 'package:test_gen_web/generation.dart';
import 'package:web/web.dart' as web;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Валидация корректного JSON завершается без передачи отчёта', () async {
    final worker = GenerationWorker();
    addTearDown(worker.terminate);
    await worker.validate('{"blocks":[{"count":1,"questions":["Вопрос"]}]}');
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
        .fetch('/assets/assets/Tinos-Regular.ttf'.toJS)
        .toDart;
    final font = (await response.arrayBuffer().toDart).toDart.asUint8List();
    final result = await worker.pdf('dir/a.json', text, {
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
