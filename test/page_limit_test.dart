import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:test_gen/test_gen.dart';

Report report(
  Object limit, {
  int count = 1,
  String text = 'A',
  bool? multipage,
}) => const ReportParser().parse(
  jsonEncode({
    'variantCount': count,
    'maxPagesPerVariant': limit,
    'isMultipage': ?multipage,
    'blocks': [
      {
        'questions': [text, 'B'],
        'count': 1,
      },
    ],
  }),
  defaultName: 'result',
);

final class RejectOnce() implements VariantPolicy {
  int calls = 0;
  @override
  Future<String?> rejection(Variant candidate) async =>
      ++calls == 1 ? 'Ещё раз' : null;
}

void main() {
  test('Лимит должен быть положительным числом', () {
    for (final value in [0, -1, '1/6', true]) {
      expect(() => report(value), throwsFormatException);
    }
  });
  test(
    'Проверки останавливаются на первом отказе. Равенство допустимо',
    () async {
      final first = RejectOnce();
      var measured = 0;
      final generator = VariantGenerator(
        policies: [first],
        measurePages: (r, v) async {
          measured++;
          return 0.5;
        },
      );
      await generator.generate(report(0.5));
      expect(first.calls, 2);
      expect(measured, 1);
    },
  );
  test(
    'Повторяется только текущий вариант, сохраняется запрет повторов',
    () async {
      final seen = <Variant>[];
      final generator = VariantGenerator(
        measurePages: (r, v) async {
          seen.add(v);
          return seen.length == 2 ? 0.6 : 0.4;
        },
      );
      final result = await generator.generate(report(0.5, count: 2));
      expect(seen.map((v) => v.number), [1, 2, 2]);
      expect(result.first.tasks.single, isNot(result.last.tasks.single));
    },
  );
  test('После 11 измерений возвращается причина отказа', () async {
    var attempts = 0;
    final generator = VariantGenerator(
      measurePages: (r, v) async {
        attempts++;
        return 0.51;
      },
    );
    await expectLater(
      generator.generate(report(0.5)),
      throwsA(
        isA<VariantRejected>().having(
          (e) => e.reason,
          'причина',
          contains('0.51'),
        ),
      ),
    );
    expect(attempts, 11);
  });
  test('Typst измеряет высоту до обрезки и учитывает переносы', () async {
    // ignore: deprecated_member_use
    final typst = TypstProcess(Directory.current.path);
    for (final multipage in [true, false]) {
      final r = report(1.5, text: 'Строка\n' * 90, multipage: multipage);
      final v = (number: 1, tasks: [r.blocks.single.candidates().first]);
      expect(await typst.measurePages(r, v), inInclusiveRange(1.3, 1.6));
    }
  });
}
