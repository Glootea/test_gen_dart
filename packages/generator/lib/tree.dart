import 'editor.dart';

typedef Action = void Function();

enum NodeKind { block, question, image, series, answer }

/// Common editor structure. Each platform supplies its own controls.
abstract class TreeView<T> {
  void edit(Action action);
  T input(
    Json item,
    String key,
    String title,
    String value,
    bool multiline,
    void Function(String) update,
  );
  T node(
    Json item,
    String title,
    NodeKind kind,
    List<T> children,
    Action? remove,
    bool open,
  );
  T button(String title, Action action);
  T choose(List<String> paths, void Function(String) add);

  T field(
    Json item,
    String key,
    String title, {
    bool multiline = false,
    bool optional = false,
  }) {
    final value = item[key];
    return input(
      item,
      key,
      title,
      value is List ? value.join('\n') : value?.toString() ?? '',
      multiline,
      (s) => edit(() {
        if (optional && s.isEmpty) {
          item.remove(key);
          return;
        }
        item[key] = switch (key) {
          'count' => int.tryParse(s) ?? s,
          'pattern' => s.split('\n'),
          'relativeWidths' =>
            s
                .split('\n')
                .map((v) => num.tryParse(v.replaceAll(',', '.')) ?? v)
                .toList(),
          'i' when s.contains('\n') => s.split('\n'),
          _ => s,
        };
      }),
    );
  }

  List<T> solution(Json item) => [
    field(item, 'a', 'Ответ', optional: true, multiline: true),
    field(item, 'l', 'Ссылка', optional: true),
  ];
  List<T> tree(Json data, List<String> paths) {
    final blocks = data['blocks'] as List;
    return [
      field(data, 'name', 'Имя или путь результата PDF', optional: true),
      for (final (i, block) in blocks.indexed)
        blockNode(
          block,
          i,
          paths,
          blocks.length > 1 ? () => edit(() => blocks.remove(block)) : null,
        ),
      button('Добавить блок', () => edit(() => blocks.add(newBlock()))),
    ];
  }

  T blockNode(Json block, int index, List<String> paths, Action? remove) {
    final questions = block['questions'] as List;
    final images = block['images'];
    void addImage(String path) => edit(
      () => (block['images'] ??= <dynamic>[]).add(<String, dynamic>{'i': path}),
    );
    return node(
      block,
      'Блок ${index + 1} · вопросов ${questions.length}',
      NodeKind.block,
      [
        field(block, 'count', 'Заданий на вариант'),
        for (final (i, q) in questions.indexed)
          node(
            q,
            "${i + 1}. ${q['q'] == '' ? 'Новый вопрос' : q['q']}",
            NodeKind.question,
            [field(q, 'q', 'Текст вопроса', multiline: true), ...solution(q)],
            () => edit(() => questions.remove(q)),
            q['q'] == '',
          ),
        button(
          'Вопрос',
          () => edit(() => questions.add(<String, dynamic>{'q': ''})),
        ),
        if (images is Json)
          series(block, images)
        else ...[
          if (images is List)
            for (final (i, img) in images.indexed)
              node(
                img,
                'Изображение ${i + 1}',
                NodeKind.image,
                [
                  field(img, 'i', 'Пути, по одному в строке', multiline: true),
                  ...solution(img),
                ],
                () => edit(() => images.remove(img)),
                img['i'] == '',
              ),
          button('Изображение', () => addImage('')),
          if (paths.isNotEmpty) choose(paths, addImage),
          if (images == null || images.isEmpty)
            button(
              'Серия по шаблону',
              () => edit(
                () => block['images'] = <String, dynamic>{
                  'pattern': ['img/%d.png'],
                  'answers': <String, dynamic>{},
                },
              ),
            ),
        ],
      ],
      remove,
      index == 0 || questions.length == 1 && questions.first['q'] == '',
    );
  }

  T series(Json block, Json spec) {
    final answers = spec['answers'] as Json;
    return node(
      spec,
      'Серия изображений',
      NodeKind.series,
      [
        field(
          spec,
          'pattern',
          'Шаблоны с %d, по одному в строке',
          multiline: true,
        ),
        field(
          spec,
          'relativeWidths',
          'Относительные ширины, по одной в строке',
          multiline: true,
          optional: true,
        ),
        for (final e in answers.entries)
          node(
            e.value,
            'Набор ${e.key}',
            NodeKind.answer,
            solution(e.value),
            () => edit(() => answers.remove(e.key)),
            false,
          ),
        button(
          'Ответ для набора',
          () => edit(() {
            var i = 1;
            while (answers.containsKey('$i')) {
              i++;
            }
            answers['$i'] = <String, dynamic>{};
          }),
        ),
      ],
      () => edit(() => block.remove('images')),
      true,
    );
  }
}
