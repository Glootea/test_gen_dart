import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  final script = File('bin/test_gen.dart').absolute.path;
  late Directory dir;
  late Directory input;
  late File config;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('test_gen_');
    input = dir.createTempSync('input_');
    config = File('${input.path}/работа.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));
  Future<ProcessResult> run([String? name]) => Process.run(
    Platform.resolvedExecutable,
    [script, config.path, ?name],
    workingDirectory: dir.path,
  );

  for (final name in ['Итог 1', 'Итог 1.pdf', 'Итог 1.typ']) {
    test('Имя из CLI имеет приоритет — $name', () async {
      config.writeAsStringSync(
        '{"name":"Другое","variantCount":1,"blocks":[{"count":1,"questions":["A"]}]}',
      );
      final result = await run(name);
      expect(result.exitCode, 0, reason: result.stderr.toString());
      for (final ext in ['typ', 'pdf']) {
        expect(File('${dir.path}/Итог 1.$ext').existsSync(), isTrue);
      }
      expect(dir.listSync(), hasLength(3));
    });
  }

  test('Абсолютный путь к новой папке с завершающим слешем', () async {
    config.writeAsStringSync(
      '{"variantCount":1,"blocks":[{"count":1,"questions":["A"]}]}',
    );
    final target = '${dir.path}/Класс/Новый каталог/';
    final result = await run(target);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    expect(File('$targetработа.pdf').existsSync(), isTrue);
    expect(File('$targetработа.typ').existsSync(), isTrue);
  });

  test('Существующий каталог определяется в рабочей директории', () async {
    config.writeAsStringSync(
      '{"variantCount":1,"blocks":[{"count":1,"questions":["A"]}]}',
    );
    final target = Directory('${dir.path}/out')..createSync();
    final result = await run('out');
    expect(result.exitCode, 0, reason: result.stderr.toString());
    expect(File('${target.path}/работа.pdf').existsSync(), isTrue);
    expect(input.listSync(), hasLength(1));
  });

  test('Неизвестный рендерер отклоняется до чтения файла', () async {
    final result = await run('--renderer=other');
    expect(result.exitCode, 64);
    expect(result.stderr, contains('--renderer'));
  });

  test(
    'Dart создаёт только PDF с изображениями и ответами без Typst',
    () async {
      config.writeAsStringSync(
        jsonEncode({
          'variantCount': 2,
          'showAnswer': true,
          'showLink': true,
          'maxPagesPerVariant': 0.5,
          'blocks': [
            {
              'count': 1,
              'questions': [
                {'q': 'Пример', 'l': 'https://example.org'},
              ],
              'images': {
                'pattern': ['fig-%d.svg'],
                'relativeWidths': [0.1],
                'answers': {'1': 'Да', '2': 'Нет'},
              },
            },
          ],
        }),
      );
      for (final i in [1, 2]) {
        File('${input.path}/fig-$i.svg').writeAsStringSync(
          '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><circle cx="5" cy="5" r="4"/></svg>',
        );
      }
      final result = await Process.run(
        Platform.resolvedExecutable,
        [script, '--renderer=dart', config.path, 'Год/Класс/Кириллица.pdf'],
        workingDirectory: dir.path,
        environment: {'PATH': dir.path},
      );
      expect(result.exitCode, 0, reason: result.stderr.toString());
      final base = '${dir.path}/Год/Класс/Кириллица';
      expect(
        File('$base.pdf').readAsBytesSync().take(5),
        ascii.encode('%PDF-'),
      );
      expect(File('$base.typ').existsSync(), isFalse);
    },
  );

  test('Dart применяет ограничение до записи PDF', () async {
    config.writeAsStringSync(
      '{"variantCount":1,"maxPagesPerVariant":0.001,"blocks":[{"count":1,"questions":["A"]}]}',
    );
    final result = await run('--renderer=dart');
    expect(result.exitCode, 1);
    expect(result.stderr, contains('10 повторных'));
    expect(dir.listSync(), hasLength(1));
  });

  test('Отключение политик через CLI не изменяет файл конфигурации', () async {
    const source =
        '{"noConsecutiveRepeats":true,"maxPagesPerVariant":0.001,"blocks":[{"count":1,"questions":["A"]}]}';
    config.writeAsStringSync(source);
    final result = await Process.run(Platform.resolvedExecutable, [
      script,
      '--variants=2',
      config.path,
      'Итог',
      '--allow-consecutive-repeats',
      '--no-max-pages-per-variant',
      '--answers',
      '--links',
      '--font-size=11',
    ], workingDirectory: dir.path);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    expect(config.readAsStringSync(), source);
    final typ = File('${dir.path}/Итог.typ').readAsStringSync();
    expect(typ, contains('answers: true, links: true, multipage: false'));
    expect(typ, contains('size: 11.0pt'));
  });

  test('Невыполнимое условие останавливает CLI до записи файлов', () async {
    config.writeAsStringSync('{"blocks":[{"count":1,"questions":["A"]}]}');
    final result = await run();
    expect(result.exitCode, 1);
    expect(result.stderr, contains('Блок 1'));
    expect(dir.listSync(), hasLength(1));
  });

  test('Шесть вариантов с лимитом 1/6 помещаются на страницу', () async {
    config.writeAsStringSync(
      jsonEncode({
        'variantCount': 6,
        'maxPagesPerVariant': 1 / 6,
        'noConsecutiveRepeats': false,
        'blocks': [
          {
            'questions': ['Строка\n' * 8],
            'count': 1,
          },
        ],
      }),
    );
    final result = await run();
    expect(result.exitCode, 0, reason: result.stderr.toString());
    final source = File('${dir.path}/работа.typ');
    await source.writeAsString(
      '\n#context [#metadata(counter(page).final().first()) <pages>]',
      mode: FileMode.append,
    );
    final pages = await Process.run('typst', [
      'eval',
      '--in',
      source.path,
      'query(<pages>).first().value',
    ]);
    expect(
      pages.stdout.toString().trim(),
      '1',
      reason: pages.stderr.toString(),
    );
  });

  test('Превышение лимита не оставляет файлов', () async {
    config.writeAsStringSync(
      '{"variantCount":1,"maxPagesPerVariant":0.001,"blocks":[{"count":1,"questions":["A"]}]}',
    );
    final result = await run();
    expect(result.exitCode, 1);
    expect(result.stderr, contains('10 повторных'));
    expect(dir.listSync(), hasLength(1));
  });

  test('Сборка PDF с ответами и повторная компиляция без JSON', () async {
    config.writeAsStringSync(
      jsonEncode({
        'name': 'Архив/Класс/Моя работа.pdf',
        'variantCount': 2,
        'noConsecutiveRepeats': false,
        'showAnswer': true,
        'showLink': true,
        'isMultipage': true,
        'blocks': [
          {
            'count': 1,
            'questions': [
              {
                'q': '#panic("oops")\n[текст]',
                'a': '42',
                'l': 'https://example.org',
              },
            ],
          },
          {
            'count': 1,
            'questions': [''],
            'images': {
              'pattern': ['fig-%d.svg'],
              'relativeWidths': [0.5],
              'answers': {'1': 'Да'},
            },
          },
        ],
      }),
    );
    File('${input.path}/fig-1.svg').writeAsStringSync(
      '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><circle cx="5" cy="5" r="4"/></svg>',
    );
    final result = await run('--renderer=typst');
    expect(result.exitCode, 0, reason: result.stderr.toString());
    final base = '${dir.path}/Архив/Класс/Моя работа';
    expect(File('$base.pdf').readAsBytesSync().take(5), ascii.encode('%PDF-'));
    config.deleteSync();
    File('${input.path}/fig-1.svg').deleteSync();
    final rebuild = await Process.run('typst', [
      'compile',
      '$base.typ',
      '$base-2.pdf',
    ]);
    expect(rebuild.exitCode, 0, reason: rebuild.stderr.toString());
  });
}
