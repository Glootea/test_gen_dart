import 'dart:convert';
import 'dart:io';

import 'package:test_gen_core/test_gen_core.dart';
import 'package:test_gen_core/output.dart';
import 'package:path/path.dart' as p;

import 'typst.dart';

@Deprecated(
  'Поддержка Typst остановлена до явного уведомления. Обновляйте только интерфейсы для совместимости. Реализацию не изменяйте.',
)
final class const TypstProcess(
  final String directory, {
  final TypstRenderer renderer = const TypstRenderer(),
}) implements ReportRenderer {
  @override
  Future<double> measurePages(Report report, Variant variant) async {
    final source = renderer.render(report, [variant], probe: true);
    final value = await _evaluate(source, 'query(<usage>).first().value');
    return double.parse(value.trim());
  }

  Future<String> _evaluate(String source, String expression) async {
    final process = await Process.start('typst', [
      'eval',
      '--in',
      '-',
      expression,
    ], workingDirectory: directory);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    process.stdin.add(utf8.encode(source));
    await process.stdin.close();
    if (await process.exitCode != 0) throw FormatException(await errors);
    return output;
  }

  @override
  Future<int> publish(Report report, List<Variant> variants) async {
    final output = await ReportOutput.prepare(directory, report.name);
    final base = output.base;
    final images = await output.stageImages(variants);
    await File('$base.typ')
        .writeAsString(renderer.render(report, variants, imagePaths: images));
    stdout.writeln('$base.typ');
    final process = await Process.start('typst', [
      'compile',
      '$base.typ',
      '$base.pdf',
    ], mode: ProcessStartMode.inheritStdio);
    final code = await process.exitCode;
    if (code == 0) stdout.writeln('$base.pdf');
    return code;
  }
}

extension on ReportOutput {
  // Typst не разрешает читать файлы вне каталога документа.
  Future<Map<String, String>> stageImages(List<Variant> variants) async {
    if (p.equals(sourceDirectory, p.dirname(base))) return const {};
    final paths = {
      for (final variant in variants)
        for (final task in variant.tasks) ...?task.illustration?.paths,
    };
    final staged = <String, String>{};
    for (final path in paths) {
      final relative = p.normalize(path.replaceFirst(RegExp(r'^/+'), ''));
      final source = p.normalize(p.join(sourceDirectory, relative));
      if (!p.isWithin(sourceDirectory, source)) {
        throw FormatException('Изображение вне каталога конфигурации: $path');
      }
      final target = p.join('$base.assets', relative);
      await Directory(p.dirname(target)).create(recursive: true);
      if (!p.equals(source, target)) await File(source).copy(target);
      staged[path] = p.relative(target, from: p.dirname(base));
    }
    return staged;
  }
}
