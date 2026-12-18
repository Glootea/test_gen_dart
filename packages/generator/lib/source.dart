import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:test_gen_core/test_gen_core.dart';

final class Source<F extends Object>(
  final String path,
  final String json,
  final Map<String, F> files,
  final Future<Uint8List> Function(F) read,
) {
  F? image(String name) =>
      files[p.posix.normalize(p.posix.join(p.posix.dirname(path), name))];

  Report parse([Map<String, Object?> options = const {}]) =>
      ReportParser(imageExists: (name) => image(name) != null).parse(
        json,
        defaultName: p.posix.basenameWithoutExtension(path),
        overrides: options,
      );

  Future<Map<String, Uint8List>> readImages(Report report) async {
    final images = <String, Uint8List>{};
    for (final block in report.blocks) {
      for (final illustration in block.images) {
        for (final path in illustration.paths) {
          final name = path.replaceFirst(RegExp(r'^/+'), '');
          if (images.containsKey(name)) continue;
          final file = image(name);
          if (file == null) {
            throw FormatException(
              'Нет файла «$path». Выберите папку с JSON и изображениями.',
            );
          }
          images[name] = await read(file);
        }
      }
    }
    return images;
  }
}
