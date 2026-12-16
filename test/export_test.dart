import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:test_gen/src/cli.dart';
import 'package:test_gen/test_gen.dart';

import 'cli_script.dart';

void main() {
  test('Число колонок должно быть положительным целым', () {
    for (final n in ['0', '-1', '1.2']) {
      expect(
        () => CommandLine().parse(['a.json', '--ans-table', '--col=$n']),
        throwsFormatException,
      );
    }
  });

  for (final form in [false, true]) {
    test(
      'Dart PDF связывает задания с ответами в конце, ansTable=$form',
      () async {
        final dir = Directory.systemTemp.createTempSync('links_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final report = const ReportParser().parse(
          jsonEncode({
            'showAnswer': true,
            'ansTable': form,
            'col': 2,
            'variantCount': 2,
            'noConsecutiveRepeats': false,
            'blocks': [
              {
                'count': 2,
                'questions': [
                  {'q': 'А', 'a': '1'},
                  {'q': 'Б', 'a': '2'},
                ],
              },
            ],
          }),
          defaultName: '${dir.path}/links',
        );
        await generateReport(report, DartPdfRenderer(dir.path));
        final pdf = latin1.decode(
          File('${dir.path}/links.pdf').readAsBytesSync(),
        );
        final pages = RegExp(r'/Kids\[(\d+) 0 R (\d+) 0 R\]').firstMatch(pdf)!;
        for (final id in ['1-1', '1-2', '2-1', '2-2']) {
          expect(pdf, contains('(question-$id)<</D[${pages[1]} 0 R/XYZ'));
          expect(pdf, contains('(answer-$id)<</D[${pages[2]} 0 R/XYZ'));
          expect(pdf, contains('/GoTo/D(answer-$id)'));
          expect(pdf, contains('/GoTo/D(question-$id)'));
        }
      },
    );
  }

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
          ...cliScript(engine),
          'config.json',
          'out/Варианты.pdf',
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
