import 'dart:typed_data';

import 'package:dart_renderer/dart_renderer.dart';
import 'package:path/path.dart' as p;
import 'package:test_gen_core/test_gen_core.dart';

Future<Map<String, Uint8List>> renderPdf(
  Report report,
  Map<String, Uint8List> images,
  ByteData font,
) async {
  final output = <String, Uint8List>{};
  await generateReport(
    report,
    DartPdfRenderer.memory(
      font: font,
      readImage: (name) => images[name]!,
      save: (name, bytes) async {
        output['${p.posix.basename(name)}.pdf'] = bytes;
      },
    ),
  );
  return output;
}
