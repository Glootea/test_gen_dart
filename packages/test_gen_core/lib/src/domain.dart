typedef Solution = ({String? answer, String? link});

final class const Prompt(final String text, [final Solution? solution]) {}

final class Illustration(
  List<String> paths, {
  List<num>? widths,
  final Solution? solution,
  final bool naturalSize = false,
  final bool structuredAnswer = false,
}) {
  final List<String> paths = List.unmodifiable(paths);
  final List<num> widths = List.unmodifiable(
    widths ?? List.filled(paths.length, 1),
  );
}

final class const Task(final Prompt prompt, final Illustration? illustration) {
  String? get answer =>
      (illustration == null ? prompt.solution : illustration!.solution)?.answer;

  // Ответ, ссылка и размеры не меняют идентичность задания.
  @override
  bool operator ==(Object other) {
    if (other is! Task || prompt.text != other.prompt.text) return false;
    final a = illustration?.paths ?? const <String>[];
    final b = other.illustration?.paths ?? const <String>[];
    return a.length == b.length && a.indexed.every((e) => e.$2 == b[e.$1]);
  }

  @override
  int get hashCode => Object.hash(
    prompt.text,
    Object.hashAll(illustration?.paths ?? const <String>[]),
  );
}

final class QuestionBlock(
  final int count,
  List<Prompt> questions,
  List<Illustration> images,
) {
  final List<Prompt> questions = List.unmodifiable(questions);
  final List<Illustration> images = List.unmodifiable(images);

  List<Task> candidates() => [
    for (final prompt in questions.isEmpty ? [const Prompt('')] : questions)
      if (images.isEmpty)
        Task(prompt, null)
      else
        for (final image in images) Task(prompt, image),
  ];
}

final class Report({
  required final String name,
  required List<QuestionBlock> blocks,
  final double? maxPagesPerVariant,
  final double fontSize = 10,
  final int variantCount = 15,
  final int initialSeed = 0,
  final bool numberBaseSubscripts = true,
  final bool both = false,
  final bool ansTable = false,
  final int col = 1,
  final bool showAnswer = false,
  final bool showLink = false,
  final bool isMultipage = false,
  final bool noConsecutiveRepeats = true,
}) {
  final List<QuestionBlock> blocks = List.unmodifiable(blocks);

  List<Report> get editions =>
      both ? [_edition(false), _edition(true)] : [this];

  Report _edition(bool answers) => Report(
    name: answers ? '$name-ans' : name,
    blocks: blocks,
    maxPagesPerVariant: maxPagesPerVariant,
    fontSize: fontSize,
    variantCount: variantCount,
    initialSeed: initialSeed,
    numberBaseSubscripts: numberBaseSubscripts,
    showAnswer: answers,
    ansTable: ansTable,
    col: col,
    showLink: showLink,
    isMultipage: isMultipage,
    noConsecutiveRepeats: noConsecutiveRepeats,
  );
}

typedef Variant = ({int number, List<Task> tasks});
