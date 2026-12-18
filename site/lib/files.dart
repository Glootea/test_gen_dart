import 'dart:js_interop';

import 'dart:typed_data';

import 'package:generator/source.dart';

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

Source<web.File> browserSource(
  String path,
  String json,
  Map<String, web.File> files,
) => Source(
  path,
  json,
  files,
  (file) async => (await file.arrayBuffer().toDart).toDart.asUint8List(),
);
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
