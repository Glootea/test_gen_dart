import 'dart:convert';
import 'dart:typed_data';

import 'package:squadron/squadron.dart';
import 'package:test_gen_core/test_gen_core.dart';
import 'package:web/web.dart' as web;

import 'files.dart';
import 'render.dart';
import 'generation.activator.g.dart';

part 'generation.worker.g.dart';

@SquadronService(
  pool: false,
  targetPlatform: TargetPlatform.web,
  baseUrl: '~/assets/assets',
)
base class Generation {
  @squadronMethod
  Future<Map<String, dynamic>> open(String text, String name) async {
    final r = const ReportParser(expandImageSequences: false)
        .parse(text, defaultName: name);
    return {
      // JS Number arrives as double in WASM. BigInt preserves both the
      // integer type and all 64 bits across the worker boundary.
      'data': jsonDecode(
        text,
        reviver: (_, value) => value is int ? BigInt.from(value) : value,
      ),
      'flags': {
        'both': r.both,
        'showAnswer': r.showAnswer,
        'ansTable': r.ansTable,
        'showLink': r.showLink,
        'numberBaseSubscripts': r.numberBaseSubscripts,
        'isMultipage': r.isMultipage,
        'noConsecutiveRepeats': r.noConsecutiveRepeats,
        'limit': r.maxPagesPerVariant != null,
      },
      'values': {
        'variantCount': '${r.variantCount}',
        'initialSeed': '${r.initialSeed}',
        'fontSize': '${r.fontSize}',
        'col': '${r.col}',
        'maxPagesPerVariant': '${r.maxPagesPerVariant ?? 1}',
      },
    };
  }

  @squadronMethod
  Future<void> validate(String text) async {
    // Squadron forwards the runtime result, and Report cannot be cloned.
    const ReportParser(expandImageSequences: false)
        .parse(text, defaultName: 'test');
  }

  @squadronMethod
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, dynamic> files,
    Uint8List font,
  ) async {
    final source = Source(path, text, files.cast<String, web.File>());
    final report = source.parse();
    return renderPdf(
      report,
      await source.readImages(report),
      ByteData.sublistView(font),
    );
  }
}
