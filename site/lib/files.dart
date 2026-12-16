import 'dart:js_interop';

import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:test_gen_core/test_gen_core.dart';
import 'package:web/web.dart' as web;

Future<Map<String, web.File>> pickFiles(bool folder) async {
  final input = web.HTMLInputElement()..type = 'file';
  if (folder) {
    input.setAttribute('webkitdirectory', '');
  } else {
    input.accept = '.json,application/json';
  }
  final event = Future.any([
    input.onChange.first,
    web.EventStreamProviders.cancelEvent.forTarget(input).first,
  ]);
  input.click();
  if ((await event).type == 'cancel') return {};
  final files = input.files!;
  return {
    for (var i = 0; i < files.length; i++)
      (folder ? files.item(i)!.webkitRelativePath : files.item(i)!.name): files
          .item(i)!,
  };
}

final class Source(
  final String path,
  final String json,
  final Map<String, web.File> files,
) {
  web.File? image(String name) =>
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
          images[name] = (await file.arrayBuffer().toDart).toDart.asUint8List();
        }
      }
    }
    return images;
  }
}

void download(String name, Uint8List bytes, {String mime = 'application/pdf'}) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..click();
  Future.delayed(
    const Duration(seconds: 30),
    () => web.URL.revokeObjectURL(url),
  );
}
