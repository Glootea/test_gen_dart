import 'package:test/test.dart';
import 'package:test_gen/src/cli.dart';
import 'package:test_gen/test_gen.dart';

const config = '''{
  "variantCount": 5, "initialSeed": 18, "fontSize": 12,
  "showAnswer": true, "showLink": false,
  "maxPagesPerVariant": 2, "noConsecutiveRepeats": false,
  "blocks": [{"count": 1, "questions": ["A", "B"]}]
}''';

Report parse(List<String> flags) {
  final options = CommandLine().parse(['report.json', ...flags])!;
  return const ReportParser().parse(
    config,
    defaultName: 'report',
    overrides: options.overrides,
  );
}

void main() {
  test('Без флагов сохраняются настройки JSON', () {
    final r = parse([]);
    expect(r.variantCount, 5);
    expect(r.initialSeed, 18);
    expect(r.fontSize, 12);
    expect(r.showAnswer, isTrue);
    expect(r.showLink, isFalse);
    expect(r.noConsecutiveRepeats, isFalse);
    expect(r.maxPagesPerVariant, 2);
    expect(r.isMultipage, isTrue);
  });
  test('Флаги переопределяют настройки генерации и оформления', () {
    final r = parse([
      '--variants',
      '3',
      '--seed=-7',
      '--no-answers',
      '--links',
      '--no-multipage',
      '--font-size=9.5',
      '--no-consecutive-repeats',
    ]);
    expect(r.variantCount, 3);
    expect(r.initialSeed, -7);
    expect(r.fontSize, 9.5);
    expect(r.showAnswer, isFalse);
    expect(r.showLink, isTrue);
    expect(r.noConsecutiveRepeats, isTrue);
    expect(r.maxPagesPerVariant, 2);
    expect(r.isMultipage, isFalse);
  });
  test('Режим переноса определяется после применения лимита', () {
    final limited = parse(['--max-pages-per-variant=0.25']);
    expect(limited.maxPagesPerVariant, 0.25);
    expect(limited.isMultipage, isFalse);
    final unrestricted = parse(['--no-max-pages-per-variant']);
    expect(unrestricted.maxPagesPerVariant, isNull);
    expect(unrestricted.isMultipage, isFalse);
    expect(
      parse(['--no-max-pages-per-variant', '--multipage']).isMultipage,
      isTrue,
    );
  });
  test('Недопустимые параметры отклоняются до генерации', () {
    for (final flags in [
      ['--variants=0'],
      ['--seed=0.5'],
      ['--font-size=-1'],
      ['--max-pages-per-variant=NaN'],
      ['--max-pages-per-variant=0'],
      ['--max-pages-per-variant=1', '--no-max-pages-per-variant'],
      ['--allow-consecutive-repeats', '--no-consecutive-repeats'],
    ]) {
      expect(
        () => parse(flags),
        throwsFormatException,
        reason: flags.join(' '),
      );
    }
  });
  test('Справка не требует пути к JSON', () {
    expect(CommandLine().parse(['--help']), isNull);
  });
}
