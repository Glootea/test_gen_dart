import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';
import 'package:test_gen/test_gen.dart';

void main() {
  test('Последняя строка задания отделена от следующего заголовка', () async {
    final dir = Directory.systemTemp.createTempSync('variant_spacing_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final report = const ReportParser().parse(
      '{"maxPagesPerVariant":0.16666666666666666,"variantCount":2,"noConsecutiveRepeats":false,"blocks":[{"count":1,"questions":["A"]}]}',
      defaultName: 'two',
    );
    // ignore: deprecated_member_use
    final renderer = TypstProcess(dir.path);
    final variants = await VariantGenerator(measurePages: renderer.measurePages)
        .generate(report);
    // ignore: deprecated_member_use
    final source = const TypstRenderer().render(report, variants);
    await File('${dir.path}/two.typ').writeAsString(source);
    final result = await Process.run('typst', [
      'compile',
      '--ppi',
      '144',
      'two.typ',
      'two.png',
    ], workingDirectory: dir.path);
    expect(result.exitCode, 0, reason: result.stderr.toString());
    final page = img.decodePng(File('${dir.path}/two.png').readAsBytesSync())!;
    // На правой половине страницы есть только пунктир. При 144 dpi
    // отступ 7 pt даёт 14 пикселей с поправкой на сглаживание.
    final textRows = <int>[];
    final cutRows = <int>[];
    for (var y = 0; y < page.height; y++) {
      var text = false;
      var cut = false;
      for (var x = 0; x < page.width; x++) {
        final pixel = page.getPixel(x, y);
        if (pixel.a < 10 || pixel.r > 240) continue;
        if (x > page.width / 2) {
          cut = true;
          break;
        }
        text = true;
      }
      if (cut) {
        cutRows.add(y);
      } else if (text) {
        textRows.add(y);
      }
    }
    expect(cutRows, isNotEmpty);
    final before = textRows.lastWhere((y) => y < cutRows.first);
    final after = textRows.firstWhere((y) => y > cutRows.last);
    expect(cutRows.first - before, greaterThanOrEqualTo(12));
    expect(after - cutRows.last, greaterThanOrEqualTo(12));
  });
}
