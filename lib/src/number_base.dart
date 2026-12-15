import 'domain.dart';

enum TextPosition { normal, subscript, superscript }

typedef TextPart = ({String text, TextPosition position});

final class const NumberBasePolicy({final bool enabled = true}) {
  static final _notation = RegExp(
    r'\\?_\{([0-9]+)\}|\^(?:\{([0-9]+)\}|([0-9]+))',
  );

  Iterable<TextPart> parts(String text) sync* {
    if (!enabled) {
      yield (text: text, position: TextPosition.normal);
      return;
    }
    var start = 0;
    for (final match in _notation.allMatches(text)) {
      if (start < match.start) {
        yield (
          text: text.substring(start, match.start),
          position: TextPosition.normal,
        );
      }
      if (match[1] case final String base) {
        yield (text: base, position: TextPosition.subscript);
      } else {
        yield (text: match[2] ?? match[3]!, position: TextPosition.superscript);
      }
      start = match.end;
    }
    if (start < text.length) {
      yield (text: text.substring(start), position: TextPosition.normal);
    }
  }

  String format(String text) => parts(text).map(_formatPart).join();

  String _formatPart(TextPart part) {
    final digits = switch (part.position) {
      TextPosition.normal => null,
      TextPosition.subscript => '₀₁₂₃₄₅₆₇₈₉',
      TextPosition.superscript => '⁰¹²³⁴⁵⁶⁷⁸⁹',
    };
    if (digits == null) return part.text;
    return part.text.codeUnits.map((digit) => digits[digit - 0x30]).join();
  }
}

extension ReportText on Report {
  NumberBasePolicy get numberBases =>
      NumberBasePolicy(enabled: numberBaseSubscripts);
}
