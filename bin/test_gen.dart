import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test_gen/test_gen.dart';
import 'package:test_gen/src/cli.dart';

Future<void> main(List<String> arguments) async {
  final cli = CommandLine();
  final Options? options;
  try {
    options = cli.parse(arguments);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    stderr.writeln(cli.usage);
    exitCode = 64;
    return;
  }
  if (options == null) {
    stdout.writeln(cli.usage);
    return;
  }
  try {
    exitCode = await _generate(options);
  } on Exception catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

Future<int> _generate(Options options) async {
  final config = options.config;
  final directory = config.parent.path;
  final report = ReportParser(directory: directory).parse(
    await config.readAsString(),
    defaultName: p.basenameWithoutExtension(config.path),
    outputName: options.name,
    overrides: options.overrides,
  );
  final ReportRenderer renderer = switch (options.engine) {
    Engine.typst => TypstProcess(directory),
    Engine.dart => DartPdfRenderer(directory),
  };
  final editions = report.editions;
  final generator = VariantGenerator(
    measurePages: (_, variant) async {
      var maximum = 0.0;
      for (final edition in editions) {
        final pages = await renderer.measurePages(edition, variant);
        if (pages > maximum) maximum = pages;
      }
      return maximum;
    },
  );
  final variants = await generator.generate(report);
  for (final edition in editions) {
    final code = await renderer.publish(edition, variants);
    if (code != 0) return code;
  }
  return 0;
}
