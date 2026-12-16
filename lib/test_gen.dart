import 'package:dart_renderer/dart_renderer.dart';
import 'package:test_gen_core/test_gen_core.dart';
import 'package:typst_renderer/typst_renderer.dart';

export 'package:test_gen_core/test_gen_core.dart';
export 'package:dart_renderer/dart_renderer.dart';
export 'package:typst_renderer/typst_renderer.dart';

const rendererName = String.fromEnvironment('RENDERER', defaultValue: 'dart');

ReportRenderer createRenderer(String directory) => switch (rendererName) {
  'dart' => DartPdfRenderer(directory),
  // ignore: deprecated_member_use
  'typst' => TypstProcess(directory),
  _ => throw const FormatException('RENDERER должен быть dart или typst'),
};
