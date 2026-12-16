import 'dart:io';

import 'package:path/path.dart' as p;

final class const ReportOutput(
  final String sourceDirectory,
  final String base,
) {
  static Future<ReportOutput> prepare(String directory, String name) async {
    final base = p.normalize(p.absolute(name));
    await Directory(p.dirname(base)).create(recursive: true);
    return ReportOutput(directory, base);
  }
}
