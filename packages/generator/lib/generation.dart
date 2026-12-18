import 'dart:convert';

import 'package:test_gen_core/test_gen_core.dart';

Map<String, dynamic> openConfiguration(String text, String name) {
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

void validateConfiguration(String text) {
  // Squadron forwards the runtime result, and Report cannot be cloned.
  const ReportParser(expandImageSequences: false)
      .parse(text, defaultName: 'test');
}
