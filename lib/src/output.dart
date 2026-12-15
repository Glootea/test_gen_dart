import 'dart:io';

import 'package:path/path.dart' as p;

import 'domain.dart';

final class const ReportOutput(
  final String sourceDirectory,
  final String base,
) {
  static Future<ReportOutput> prepare(String directory, String name) async {
    final base = p.normalize(p.absolute(name));
    await Directory(p.dirname(base)).create(recursive: true);
    return ReportOutput(directory, base);
  }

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
