import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';
import 'package:test_gen/test_gen.dart';

const parser = ReportParser();
const generator = VariantGenerator();
Report parse(String data) => parser.parse(data, defaultName: 'Работа');
Future<List<Variant>> generate(String data) => generator.generate(parse(data));

class FirstIndex() implements Random {
  int calls = 0;
  @override
  int nextInt(int max) {
    calls++;
    return 0;
  }

  @override
  bool nextBool() => throw UnimplementedError();
  @override
  double nextDouble() => throw UnimplementedError();
}

void main() {
  test('Строки, объекты, декартово произведение, нумерация с 1', () {
    final dir = Directory.systemTemp.createTempSync('images_');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final name in ['a-1', 'b-1', 'a-2', 'b-2', 'a-3', 'a-4', 'b-4']) {
      File('${dir.path}/$name.png').createSync();
    }
    final block = ReportParser(directory: dir.path)
        .parse(
          '''{"blocks":[{"count":1,"questions":["",{"q":"Q","a":"A","l":"L"}],
      "images":{"pattern":["a-%d.png","b-%d.png"],"relativeWidths":[0.45,0.15],
      "answers":{"1":"X","2":{"a":"Y","l":"Z"}}}}]}''',
          defaultName: 'Пары',
        )
        .blocks
        .single;
    expect(block.candidates(), hasLength(4));
    expect(block.questions.last.solution, (answer: 'A', link: 'L'));
    expect(block.images.first.solution?.answer, 'X');
    expect(block.images.last.solution, (answer: 'Y', link: 'Z'));
    expect(block.images.last.paths, ['a-2.png', 'b-2.png']);
    expect(block.images.last.widths, [0.45, 0.15]);
  });
  test('Неполный первый набор сообщает имя файла', () {
    expect(
      () => parse(
        '{"blocks":[{"count":1,"questions":[""],"images":{"pattern":["missing-%d.png"]}}]}',
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'путь',
          contains('missing-1.png'),
        ),
      ),
    );
  });
  test('Шаблон без номера отклоняется', () {
    expect(
      () => parse(
        '{"blocks":[{"count":1,"questions":[""],"images":{"pattern":["schema.json"]}}]}',
      ),
      throwsFormatException,
    );
  });
  test('Разные формы изображений без текста', () {
    final b = parse(
      '''{"blocks":[{"count":1,"questions":[],"images":["a",{"i":"b","a":"1"},{"i":["c","d"]}]}]}''',
    ).blocks.single;
    expect(b.candidates(), hasLength(3));
    expect(b.images[1].solution?.answer, '1');
    expect(b.images.last.widths, [1, 1]);
  });
  test('Диагностика содержит путь к полю', () {
    expect(
      () => parse('{"blocks":[{"count":1,"questions":[{"q":2}]}]}'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'путь',
          contains('blocks[0].questions[0].q'),
        ),
      ),
    );
    expect(
      () =>
          parse('{"name":"bad/.pdf","blocks":[{"count":1,"questions":["A"]}]}'),
      throwsFormatException,
    );
  });
  test('При одном варианте повторы не проверяются', () async {
    expect(
      await generate(
        '{"variantCount":1,"blocks":[{"count":1,"questions":["A"]}]}',
      ),
      hasLength(1),
    );
  });
  test(
    'Проверка до выбора учитывает равенство заданий и пересечения блоков',
    () {
      for (final blocks in [
        '{"count":1,"questions":["A",{"q":"A","a":"B"}]}',
        '{"count":3,"questions":["1","2","3","4","5"]}',
        '{"count":1,"questions":["A","B"]},{"count":1,"questions":["B","C"]},{"count":1,"questions":["C","A"]}',
      ]) {
        expect(
          () => generate('{"blocks":[$blocks]}'),
          throwsA(isA<ImpossibleSelection>()),
        );
      }
    },
  );
  test(
    'Один текст с двумя разными изображениями допускает чередование',
    () async {
      final variants = await generate(
        '{"blocks":[{"count":1,"questions":["A"],"images":["a","b"]}]}',
      );
      expect(variants, hasLength(15));
      for (var i = 1; i < variants.length; i++) {
        expect(variants[i].tasks.single, isNot(variants[i - 1].tasks.single));
      }
    },
  );
  test('Одна попытка и ровно десять повторных', () {
    final random = FirstIndex();
    final pool = List.generate(12, (i) => Task(Prompt('$i'), null));
    expect(
      () => const ConsecutiveRepeatPolicy().choose(
        pool,
        pool.take(11).toSet(),
        random,
        variant: 2,
        block: 1,
        position: 1,
      ),
      throwsA(isA<SelectionFailure>()),
    );
    expect(random.calls, 11);
  });
  test('Одинаковый seed воспроизводит выбор', () async {
    String input(int seed) =>
        '{"initialSeed":$seed,"blocks":[{"count":2,"questions":["A","B","C","D","E"]}]}';
    Future<List<Task>> selection(int seed) async =>
        (await generate(input(seed))).expand((v) => v.tasks).toList();
    expect(await selection(10), await selection(10));
    expect(await selection(10), isNot(await selection(11)));
  });
  test('Встроенная библиотека совпадает с исходной', () async {
    final report = parse(
      '{"variantCount":1,"blocks":[{"count":1,"questions":["A"]}]}',
    );
    expect(
      // ignore: deprecated_member_use
      const TypstRenderer().render(report, await generator.generate(report)),
      startsWith(
        File('packages/typst_renderer/typst/components.typ').readAsStringSync(),
      ),
    );
  });

  final dir = Platform.environment['TEST_GEN_EXAMPLES'];
  if (dir != null) {
    for (final file in Directory(dir).listSync().whereType<File>().where(
      (f) => f.path.endsWith('.json') && !f.path.endsWith('/schema.json'),
    )) {
      final name = file.uri.pathSegments.last;
      test('Конфигурация $name', () async {
        Report parse(String data) =>
            ReportParser(directory: file.parent.path)
                .parse(data, defaultName: name);
        final raw = file.readAsStringSync();
        final report = parse(raw);
        final expected = report.blocks.fold(0, (n, b) => n + b.count);
        final all = await generator.generate(
          parse(
            jsonEncode({
              ...jsonDecode(raw) as Map,
              'noConsecutiveRepeats': false,
            }),
          ),
        );
        expect(all.every((v) => v.tasks.length == expected), isTrue);
        if (['6-1dop.json', 'test.json'].contains(name)) {
          expect(
            () => generator.generate(report),
            throwsA(isA<ImpossibleSelection>()),
          );
        } else {
          final variants = await generator.generate(report);
          for (var i = 1; i < variants.length; i++) {
            expect(
              variants[i].tasks.toSet().intersection(
                variants[i - 1].tasks.toSet(),
              ),
              isEmpty,
            );
          }
        }
      });
    }
  }
}
