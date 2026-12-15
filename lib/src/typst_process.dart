import 'dart:convert';
import 'dart:io';

import 'domain.dart';
import 'output.dart';
import 'renderer.dart';
import 'typst.dart';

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
