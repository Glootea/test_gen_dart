import 'dart:io';

import 'package:args/args.dart';

enum Engine { typst, dart }

final class const Options(
  final File config,
  final String? name,
  final Engine engine,
  final Map<String, Object?> overrides,
);

final class CommandLine() {
  final _parser = ArgParser()
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Показать справку.')
    ..addOption(
      'renderer',
      allowed: ['typst', 'dart'],
      defaultsTo: 'typst',
      help: 'Рендерер PDF.',
    )
    ..addOption(
      'variants',
      aliases: ['variant-count'],
      valueHelp: 'N',
      help: 'Количество вариантов.',
    )
    ..addOption(
      'seed',
      aliases: ['initial-seed'],
      valueHelp: 'N',
      help: 'Начальное значение генератора.',
    )
    ..addOption(
      'font-size',
      valueHelp: 'PT',
      help: 'Размер основного текста в пунктах.',
    )
    ..addFlag(
      'number-base-subscripts',
      help: 'Показывать основания систем счисления снизу, степени сверху.',
    )
    ..addFlag(
      'both',
      help: 'Сохранить работу и копию с ответами с суффиксом -ans.',
    )
    ..addFlag(
      'ans-table',
      help: 'Таблица для записи ответов в конце каждого варианта.',
    )
    ..addOption('col', valueHelp: 'N', help: 'Число ответов в строке таблицы.')
    ..addFlag('answers', aliases: ['show-answer'], help: 'Таблицы ответов.')
    ..addFlag('links', aliases: ['show-link'], help: 'Ссылки на задания.')
    ..addFlag(
      'multipage',
      aliases: ['is-multipage'],
      help: 'Начинать варианты с новой страницы и разрешать переносы.',
    )
    ..addFlag(
      'no-consecutive-repeats',
      negatable: false,
      help: 'Запретить повторы в соседних вариантах.',
    )
    ..addFlag(
      'allow-consecutive-repeats',
      negatable: false,
      help: 'Разрешить повторы в соседних вариантах.',
    )
    ..addOption(
      'max-pages-per-variant',
      valueHelp: 'N',
      help: 'Максимум страниц на вариант, например 0.5.',
    )
    ..addFlag(
      'no-max-pages-per-variant',
      negatable: false,
      help: 'Отключить ограничение страниц.',
    );

  String get usage =>
      'Использование: test_gen <путь к JSON> [путь к результату] [опции]\n'
      'Опции переопределяют настройки JSON только для текущего запуска.\n\n${_parser.usage}';

  Options? parse(List<String> arguments) {
    final args = _parser.parse(arguments);
    if (args.flag('help')) return null;
    if (args.rest.isEmpty || args.rest.length > 2) {
      throw const FormatException(
        'Укажите конфигурацию и при необходимости путь к результату',
      );
    }
    final renderer = Engine.values.byName(args.option('renderer')!);
    return Options(
      File(args.rest.first).absolute,
      args.rest.skip(1).firstOrNull,
      renderer,
      _overrides(args),
    );
  }

  Map<String, Object?> _overrides(ArgResults args) {
    _exclusive(args, 'no-consecutive-repeats', 'allow-consecutive-repeats');
    _exclusive(args, 'max-pages-per-variant', 'no-max-pages-per-variant');
    return {
      if (args.wasParsed('variants'))
        'variantCount': _integer(args, 'variants', positive: true),
      if (args.wasParsed('seed')) 'initialSeed': _integer(args, 'seed'),
      if (args.wasParsed('font-size')) 'fontSize': _positive(args, 'font-size'),
      if (args.wasParsed('number-base-subscripts'))
        'numberBaseSubscripts': args.flag('number-base-subscripts'),
      if (args.wasParsed('both')) 'both': args.flag('both'),
      if (args.wasParsed('ans-table')) 'ansTable': args.flag('ans-table'),
      if (args.wasParsed('col')) 'col': _integer(args, 'col', positive: true),
      if (args.wasParsed('answers')) 'showAnswer': args.flag('answers'),
      if (args.wasParsed('links')) 'showLink': args.flag('links'),
      if (args.wasParsed('multipage')) 'isMultipage': args.flag('multipage'),
      if (args.flag('no-consecutive-repeats')) 'noConsecutiveRepeats': true,
      if (args.flag('allow-consecutive-repeats')) 'noConsecutiveRepeats': false,
      if (args.wasParsed('max-pages-per-variant'))
        'maxPagesPerVariant': _positive(args, 'max-pages-per-variant'),
      if (args.flag('no-max-pages-per-variant')) 'maxPagesPerVariant': null,
    };
  }

  void _exclusive(ArgResults args, String a, String b) {
    if (args.wasParsed(a) && args.wasParsed(b)) {
      throw FormatException('Нельзя одновременно указать --$a и --$b');
    }
  }

  int _integer(ArgResults args, String key, {bool positive = false}) {
    final n = int.tryParse(args.option(key)!);
    if (n == null || (positive && n <= 0)) {
      throw FormatException(
        '--$key требует ${positive ? "положительное " : ""}целое число',
      );
    }
    return n;
  }

  double _positive(ArgResults args, String key) {
    final n = double.tryParse(args.option(key)!);
    if (n == null || !n.isFinite || n <= 0) {
      throw FormatException('--$key требует положительное число');
    }
    return n;
  }
}
