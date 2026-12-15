import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:test_gen/src/cli.dart';
import 'package:test_gen/test_gen.dart';

void main() {
  test('Число колонок должно быть положительным целым', () {
    for (final n in ['0', '-1', '1.2']) {
      expect(
        () => CommandLine().parse(['a.json', '--ans-table', '--col=$n']),
        throwsFormatException,
      );
    }
  });

  for (final engine in ['typst', 'dart']) {
    test(
      'Парный экспорт $engine с таблицей и неполной последней строкой',
      () async {
        final dir = Directory.systemTemp.createTempSync('paired_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final file = File('${dir.path}/config.json');
        file.writeAsStringSync(
          jsonEncode({
            'showAnswer': true,
            'variantCount': 3,
            'initialSeed': 24,
            'maxPagesPerVariant': 0.5,
            'blocks': [
              {
                'count': 3,
                'questions': [
                  for (var i = 1; i <= 8; i++)
                    {'q': 'Задание $i', 'a': 'Ключ $i'},
                ],
              },
            ],
          }),
        );
        final result = await Process.run(Platform.resolvedExecutable, [
          File('bin/test_gen.dart').absolute.path,
          'config.json',
          'out/Варианты.pdf',
          '--renderer=$engine',
          '--both',
          '--ans-table',
          '--col=2',
        ], workingDirectory: dir.path);
        expect(result.exitCode, 0, reason: result.stderr.toString());
        final base = '${dir.path}/out/Варианты';
        for (final suffix in ['', '-ans']) {
          expect(
            File('$base$suffix.pdf').readAsBytesSync().take(5),
            ascii.encode('%PDF-'),
          );
        }
        if (engine == 'typst') {
          final student = File('$base.typ').readAsStringSync();
          final key = File('$base-ans.typ').readAsStringSync();
          expect(student, isNot(contains('Ключ ')));
          expect(student, contains('answer-columns: 2'));
          final questions = RegExp('Задание [0-9]');
          List<String> order(String text) =>
              questions.allMatches(text).map((m) => m[0]!).toList();
          expect(order(student), hasLength(9));
          expect(order(student), order(key));
          expect(RegExp('Ключ [0-9]').allMatches(key), hasLength(9));
        }
      },
    );
  }

  test('Без --both сохраняется режим вывода ответов из JSON', () {
    final report = const ReportParser().parse(
      '{"showAnswer":true,"blocks":[{"count":1,"questions":["A"]}]}',
      defaultName: 'A',
    );
    expect(report.editions.single.showAnswer, isTrue);
    expect(report.editions.single.name, 'A');
    expect(report.editions.single.col, 1);
  });
}
