import 'dart:io';

import 'package:path/path.dart' as p;

final class const ImageSequence(
  final String directory, [
  final bool Function(String)? exists,
]) {
  Iterable<List<String>> discover(List<String> patterns, String field) sync* {
    if (!patterns.any((path) => p.normalize(path).contains('%d'))) {
      throw FormatException('$field — хотя бы один путь должен содержать %d');
    }

    for (var number = 1; ; number++) {
      final paths = [
        for (final pattern in patterns) pattern.replaceAll('%d', '$number'),
      ];
      final missing = paths.where((path) => !_exists(path)).firstOrNull;
      if (missing == null) {
        yield paths;
      } else if (number == 1) {
        throw FormatException(
          '$field — нет первого набора, отсутствует файл "$missing"',
        );
      } else {
        return;
      }
    }
  }

  bool _exists(String path) {
    // В Typst начальный / отсчитывается от корня документа.
    final relative = path.replaceFirst(RegExp(r'^/+'), '');
    return exists?.call(relative) ??
        File(p.join(directory, relative)).existsSync();
  }
}
