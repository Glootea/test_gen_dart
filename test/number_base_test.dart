import 'package:test/test.dart';
import 'package:test_gen/src/cli.dart';
import 'package:test_gen/test_gen.dart';

void main() {
  test('Числовые основания, дроби и экранированное подчёркивание', () {
    const policy = NumberBasePolicy();
    expect(
      policy.format(r'101,1_{2} = 5,5\_{10} + FF_{16}'),
      '101,1₂ = 5,5₁₀ + FF₁₆',
    );
    expect(policy.format('x_{0123456789}'), 'x₀₁₂₃₄₅₆₇₈₉');
    expect(policy.format('x_{p} x_2 x_{} x^{10}'), 'x_{p} x_2 x_{} x¹⁰');
    expect(policy.parts('A_{16}').last, (
      text: '16',
      position: TextPosition.subscript,
    ));
  });

  test('Степени с фигурными скобками и без них', () {
    const policy = NumberBasePolicy();
    expect(policy.format('2^21 + 3^{21} = x_{10}^2'), '2²¹ + 3²¹ = x₁₀²');
    expect(policy.format('2^0123456789'), '2⁰¹²³⁴⁵⁶⁷⁸⁹');
    expect(policy.format('a^{n} b^{} c^{21 d^'), 'a^{n} b^{} c^{21 d^');
    expect(policy.parts('2^21').last, (
      text: '21',
      position: TextPosition.superscript,
    ));
    expect(
      const NumberBasePolicy(enabled: false).format('2^21 x_{2}^{3}'),
      '2^21 x_{2}^{3}',
    );
  });

  test(
    'Политика применяется при выводе вопросов и ответов, сохраняя ссылки',
    () async {
      final report = const ReportParser().parse(
        '''{"variantCount":1,"showAnswer":true,"blocks":[{"count":1,"questions":[{"q":"A_{16}^21","a":"10_{10}^{21}","l":"https://example.org/_{2}"}]}]}''',
        defaultName: 'A',
      );
      final variants = await const VariantGenerator().generate(report);
      // ignore: deprecated_member_use
      final source = const TypstRenderer().render(report, variants);
      expect(source, contains('A₁₆²¹'));
      expect(source, contains('10₁₀²¹'));
      expect(source, contains('https://example.org/_{2}'));
      expect(variants.single.tasks.single.prompt.text, 'A_{16}^21');
    },
  );

  test('Настройки CLI имеют приоритет над JSON', () {
    String format(bool enabled, List<String> flags) {
      final options = CommandLine().parse(['report.json', ...flags])!;
      final report = const ReportParser().parse(
        '{"numberBaseSubscripts":$enabled,"blocks":[{"count":1,"questions":["A"]}]}',
        defaultName: 'A',
        overrides: options.overrides,
      );
      return report.numberBases.format('A_{16}');
    }

    expect(format(false, []), 'A_{16}');
    expect(format(false, ['--number-base-subscripts']), 'A₁₆');
    expect(format(true, ['--no-number-base-subscripts']), 'A_{16}');
  });
}
