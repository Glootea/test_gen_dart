import 'dart:convert';

import 'package:test_gen_core/test_gen_core.dart';

import 'components.g.dart';

@Deprecated(
  'Поддержка Typst остановлена до явного уведомления. Обновляйте только интерфейсы для совместимости. Реализацию не изменяйте.',
)
final class const TypstRenderer() {
  String render(
    Report report,
    List<Variant> variants, {
    bool probe = false,
    Map<String, String> imagePaths = const {},
  }) {
    final data = [
      for (final variant in variants)
        {
          'number': variant.number,
          'tasks': [
            for (final task in variant.tasks) _task(report, task, imagePaths),
          ],
        },
    ];
    // Код Typst получает только строковый литерал с JSON.
    final literal = jsonEncode(jsonEncode(data));
    return '''$components
#set text(size: ${report.fontSize}pt)
#let variants = json(bytes($literal))
#report(variants, answers: ${report.showAnswer}, links: ${report.showLink}, multipage: ${report.isMultipage}, probe: $probe, answer-columns: ${report.ansTable ? report.col : 0})
''';
  }

  Map<String, Object?> _task(
    Report report,
    Task task,
    Map<String, String> imagePaths,
  ) {
    final image = task.illustration;
    final paths = image?.paths.map((path) => imagePaths[path] ?? path).toList();
    final textAnswer = task.answer == null
        ? null
        : report.numberBases.format(task.answer!);
    // Совместимость с ранним return в _getAnswerForQuestion.
    final answer = image?.structuredAnswer == true
        ? {'a': ?textAnswer, 'l': ?image?.solution?.link}
        : textAnswer;
    return {
      'text': report.numberBases.format(task.prompt.text),
      'compact': task.prompt.solution == null,
      'image': image == null
          ? null
          : image.naturalSize
          ? paths!.single
          : paths,
      'widths': image?.widths,
      'answer': report.showAnswer ? answer : null,
      'link': task.prompt.solution?.link,
    };
  }
}
