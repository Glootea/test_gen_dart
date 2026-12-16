import 'dart:async';
import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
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

final class const FileDropArea({
  super.key,
  required final bool busy,
  required final ValueChanged<web.DataTransfer> onDrop,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<FileDropArea> createState() => _FileDropAreaState();
}

final class _FileDropAreaState() extends State<FileDropArea> {
  bool active = false;
  late final JSFunction listener = handle.toJS;
  static const events = ['dragenter', 'dragover', 'dragleave', 'drop'];

  @override
  void initState() {
    super.initState();
    for (final type in events) {
      web.window.addEventListener(type, listener, true.toJS);
    }
  }

  @override
  void dispose() {
    for (final type in events) {
      web.window.removeEventListener(type, listener, true.toJS);
    }
    super.dispose();
  }

  void handle(web.DragEvent event) {
    final transfer = event.dataTransfer;
    if (event.type == 'dragleave') {
      if (active && event.relatedTarget == null) setState(() => active = false);
      return;
    }
    if (transfer == null ||
        !transfer.types.toDart.any((t) => t.toDart == 'Files')) {
      return;
    }
    event.preventDefault();
    final dropping = event.type == 'drop';
    final highlight = !dropping && !widget.busy;
    if (active != highlight) setState(() => active = highlight);
    if (widget.busy) return;
    if (dropping) {
      widget.onDrop(transfer);
    } else {
      transfer.dropEffect = 'copy';
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      SafeArea(child: widget.child),
      if (active)
        const IgnorePointer(
          child: ColoredBox(
            color: Color(0xe614675e),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.file_upload_outlined,
                    color: Colors.white,
                    size: 56,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Отпустите файлы или папку',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 22),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
