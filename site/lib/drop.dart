import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

typedef InputFiles = Map<String, web.File>;

Future<InputFiles> droppedFiles(web.DataTransfer transfer) async {
  final files = <String, web.File>{};
  final folders = <web.FileSystemDirectoryEntry>[];
  // The transfer is only readable during the synchronous drop event.
  for (var i = 0; i < transfer.items.length; i++) {
    final item = transfer.items[i];
    if (item.kind != 'file') continue;
    final entry = item.webkitGetAsEntry();
    if (entry != null && entry.isDirectory) {
      folders.add(entry as web.FileSystemDirectoryEntry);
    } else {
      final file = item.getAsFile();
      if (file != null) files[file.name] = file;
    }
  }
  for (final folder in folders) {
    await readFolder(folder, files);
  }
  if (files.isEmpty) {
    throw const FormatException(
      'Не удалось прочитать файлы. Попробуйте выбрать папку вручную.',
    );
  }
  return files;
}

Future<void> readFolder(
  web.FileSystemDirectoryEntry folder,
  InputFiles files,
) async {
  final reader = folder.createReader();
  void failed(Completer<dynamic> result, String path) {
    result.completeError(FormatException('Не удалось прочитать «$path».'));
  }

  // Directory readers return batches, ending with an empty batch.
  while (true) {
    final batch = Completer<JSArray<web.FileSystemEntry>>();
    reader.readEntries(
      ((JSArray<web.FileSystemEntry> entries) => batch.complete(entries)).toJS,
      ((JSObject error) => failed(batch, folder.fullPath)).toJS,
    );
    final entries = (await batch.future).toDart;
    if (entries.isEmpty) return;
    for (final entry in entries) {
      if (entry.isDirectory) {
        await readFolder(entry as web.FileSystemDirectoryEntry, files);
      } else if (entry.isFile) {
        final result = Completer<web.File>();
        (entry as web.FileSystemFileEntry).file(
          ((web.File file) => result.complete(file)).toJS,
          ((JSObject error) => failed(result, entry.fullPath)).toJS,
        );
        files[entry.fullPath.replaceFirst(RegExp(r'^/'), '')] =
            await result.future;
      }
    }
  }
}
