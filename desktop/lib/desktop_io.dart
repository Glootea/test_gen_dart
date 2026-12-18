import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;
import 'package:generator/manager.dart';
import 'package:generator/generation.dart';
import 'package:generator/render.dart';
import 'package:generator/source.dart';

Future<Map<String, String>> collectFiles(Iterable<String> paths) async {
  final files = <String, String>{};
  for (final path in paths) {
    if (await FileSystemEntity.isDirectory(path)) {
      await for (final entity in Directory(
        path,
      ).list(recursive: true, followLinks: false)) {
        if (entity is File) {
          files[p.posix.joinAll(
                p.split(p.relative(entity.path, from: p.dirname(path))),
              )] =
              entity.path;
        }
      }
    } else {
      files[p.basename(path)] = path;
    }
  }
  return files;
}

final class DesktopIO(final Future<bool> Function() ask)
    implements GeneratorIO<String> {
  @override
  Future<bool> confirm() => ask();
  @override
  Future<Map<String, String>> pick(bool folder) async {
    final path = folder
        ? await getDirectoryPath()
        : (await openFile(
            acceptedTypeGroups: [
              const XTypeGroup(label: 'JSON', extensions: ['json']),
            ],
          ))?.path;
    return collectFiles([?path]);
  }

  @override
  Future<String> read(String file) => File(file).readAsString();
  @override
  Future<Map<String, dynamic>> open(String text, String name) async =>
      openConfiguration(text, name);
  @override
  Future<void> validate(String text) async => validateConfiguration(text);
  @override
  Future<bool> save(String name, Uint8List bytes) async {
    final location = await getSaveLocation(suggestedName: p.basename(name));
    if (location == null) return false;
    await File(location.path).writeAsBytes(bytes);
    return true;
  }

  @override
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, String> files,
  ) async {
    final font = await rootBundle.load('assets/Tinos-Regular.ttf');
    return Isolate.run(() async {
      final source = Source(
        path,
        text,
        files,
        (file) => File(file).readAsBytes(),
      );
      final report = source.parse();
      return renderPdf(report, await source.readImages(report), font);
    });
  }
}
