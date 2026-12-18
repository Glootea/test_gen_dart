import 'dart:typed_data';

import 'package:squadron/squadron.dart';
import 'package:generator/generation.dart';
import 'package:web/web.dart' as web;

import 'files.dart';

import 'package:generator/render.dart';

import 'generation.activator.g.dart';

part 'generation.worker.g.dart';

@SquadronService(
  pool: false,
  targetPlatform: TargetPlatform.web,
  baseUrl: '~/assets',
)
base class Generation {
  @squadronMethod
  Future<Map<String, dynamic>> open(String text, String name) async =>
      openConfiguration(text, name);
  @squadronMethod
  Future<void> validate(String text) async => validateConfiguration(text);
  @squadronMethod
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, dynamic> files,
    Uint8List font,
  ) async {
    final source = browserSource(path, text, files.cast<String, web.File>());
    final report = source.parse();
    return renderPdf(
      report,
      await source.readImages(report),
      ByteData.sublistView(font),
    );
  }
}
