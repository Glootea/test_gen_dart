import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:test_gen_core/test_gen_core.dart';

typedef Json = Map<String, dynamic>;

Json newBlock() => <String, dynamic>{
  'count': 1,
  'questions': <dynamic>[
    <String, dynamic>{'q': ''},
  ],
};

final class Draft._(
  final Json data,
  final Report settings,
  final Map<Json, String> shorthand,
) {
  factory Draft(String text, String defaultName) {
    final report = const ReportParser(expandImageSequences: false)
        .parse(text, defaultName: defaultName);
    final data = jsonDecode(text) as Json;
    final shorthand = <Json, String>{};
    void normalizeSolution(Json item) {
      for (final key in ['a', 'l']) {
        if (item[key] == null) item.remove(key);
      }
    }

    for (final Json block in data['blocks']) {
      void normalize(List items, String field) {
        for (final (i, item) in items.indexed) {
          if (item is String) {
            items[i] = <String, dynamic>{field: item};
            shorthand[items[i]] = field;
          } else {
            normalizeSolution(item);
          }
        }
      }

      normalize(block['questions'], 'q');
      final images = block['images'];
      if (images is List) normalize(images, 'i');
      if (images is Json) {
        final answers = images['answers'] ??= <String, dynamic>{};
        for (final key in answers.keys) {
          if (answers[key] is String) {
            answers[key] = <String, dynamic>{'a': answers[key]};
            shorthand[answers[key]] = 'a';
          } else {
            normalizeSolution(answers[key]);
          }
        }
      }
      if (images == null) block.remove('images');
    }
    return Draft._(data, report, shorthand);
  }

  String export(Json options) {
    final root = <String, dynamic>{...data, ...options}
      ..removeWhere((k, v) => v == null);
    // Preserve shorthand answers, which the Typst renderer treats separately.
    Object? encode(Object? value) {
      if (value is List) return value.map(encode).toList();
      if (value is Json) {
        final key = shorthand[value];
        if (key != null && value.length == 1 && value[key] is String) {
          return value[key];
        }
        return value.map((k, v) => MapEntry(k, encode(v)));
      }
      if (value is num && !value.isFinite) {
        throw const FormatException('Введите конечное число.');
      }
      return value;
    }

    final text = const JsonEncoder.withIndent('  ').convert(encode(root));
    const ReportParser(expandImageSequences: false)
        .parse(text, defaultName: 'test');
    return text;
  }
}

final class const TestTree({
  super.key,
  required final Json data,
  final List<String> imagePaths = const [],
  required final VoidCallback changed,
}) extends StatelessWidget {
  void edit(VoidCallback action) {
    action();
    changed();
  }

  @override
  Widget build(BuildContext context) {
    final blocks = data['blocks'] as List;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TreeField(
          edit,
          data,
          'name',
          'Имя или путь результата PDF',
          optional: true,
        ),
        for (final (i, block) in blocks.indexed)
          _BlockNode(
            key: ObjectKey(block),
            block: block,
            imagePaths: imagePaths,
            index: i,
            edit: edit,
            remove: blocks.length > 1 ? () => blocks.remove(block) : null,
          ),
        _AddButton(edit, 'Добавить блок', () => blocks.add(newBlock())),
      ],
    );
  }
}

typedef _Edit = void Function(VoidCallback action);

final class const _TreeField(
  final _Edit edit,
  final Json item,
  final String property,
  final String label, {
  final bool multiline = false,
  final bool optional = false,
  final Object? Function(String)? parse,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final value = item[property];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextFormField(
        key: ValueKey((item, property)),
        initialValue: value is List
            ? value.join('\n')
            : value?.toString() ?? '',
        maxLines: multiline ? null : 1,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (v) => edit(() {
          if (optional && v.isEmpty) {
            item.remove(property);
          } else {
            item[property] = parse == null ? v : parse!(v);
          }
        }),
      ),
    );
  }
}

final class const _AddButton(
  final _Edit edit,
  final String label,
  final VoidCallback action,
) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => edit(action),
    icon: const Icon(Icons.add),
    label: Text(label),
  );
}

final class _TreeNode(
  final _Edit edit,
  Json item,
  final String title,
  final IconData icon,
  final List<Widget> children,
  final VoidCallback? remove, {
  final bool open = true,
}) extends StatelessWidget {
  this : super(key: ObjectKey(item));

  @override
  Widget build(BuildContext context) => ExpansionTile(
    initiallyExpanded: open,
    maintainState: false,
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(left: 10, bottom: 4),
    leading: Icon(icon, size: 20),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: remove == null
        ? null
        : IconButton(
            tooltip: 'Удалить · $title',
            color: Theme.of(context).colorScheme.error,
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () => edit(remove!),
          ),
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

final class const _SolutionFields(final _Edit edit, final Json item)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    children: [
      _TreeField(edit, item, 'a', 'Ответ', optional: true, multiline: true),
      _TreeField(edit, item, 'l', 'Ссылка', optional: true),
    ],
  );
}

final class const _ImageSeries(
  final Json block,
  final Json spec,
  final _Edit edit,
) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final answers = spec['answers'] as Json;
    return _TreeNode(
      edit,
      spec,
      'Серия изображений',
      Icons.photo_library_outlined,
      [
        _TreeField(
          edit,
          spec,
          'pattern',
          'Шаблоны с %d, по одному в строке',
          multiline: true,
          parse: (s) => s.split('\n'),
        ),
        _TreeField(
          edit,
          spec,
          'relativeWidths',
          'Относительные ширины, по одной в строке',
          multiline: true,
          optional: true,
          parse: (s) => s
              .split('\n')
              .map((v) => num.tryParse(v.replaceAll(',', '.')) ?? v)
              .toList(),
        ),
        for (final entry in answers.entries)
          _TreeNode(
            edit,
            entry.value,
            'Набор ${entry.key}',
            Icons.tag,
            [_SolutionFields(edit, entry.value)],
            () => answers.remove(entry.key),
            open: false,
          ),
        _AddButton(edit, 'Ответ для набора', () {
          var i = 1;
          while (answers.containsKey('$i')) {
            i++;
          }
          answers['$i'] = <String, dynamic>{};
        }),
      ],
      () => block.remove('images'),
    );
  }
}

final class const _BlockNode({
  super.key,
  required final Json block,
  required final List<String> imagePaths,
  required final int index,
  required final _Edit edit,
  required final VoidCallback? remove,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final questions = block['questions'] as List;
    final images = block['images'];
    return _TreeNode(
      edit,
      block,
      'Блок ${index + 1} · вопросов ${questions.length}',
      Icons.folder_outlined,
      [
        _TreeField(
          edit,
          block,
          'count',
          'Заданий на вариант',
          parse: (s) => int.tryParse(s) ?? s,
        ),
        for (final (i, q) in questions.indexed)
          _TreeNode(
            edit,
            q,
            '${i + 1}. ${q['q'] == '' ? 'Новый вопрос' : q['q']}',
            Icons.help_outline,
            [
              _TreeField(edit, q, 'q', 'Текст вопроса', multiline: true),
              _SolutionFields(edit, q),
            ],
            () => questions.remove(q),
            open: q['q'] == '',
          ),
        _AddButton(
          edit,
          'Вопрос',
          () => questions.add(<String, dynamic>{'q': ''}),
        ),
        if (images is Json)
          _ImageSeries(block, images, edit)
        else ...[
          if (images is List)
            for (final (i, img) in images.indexed)
              _TreeNode(
                edit,
                img,
                'Изображение ${i + 1}',
                Icons.image_outlined,
                [
                  _TreeField(
                    edit,
                    img,
                    'i',
                    'Пути, по одному в строке',
                    multiline: true,
                    parse: (s) => s.contains('\n') ? s.split('\n') : s,
                  ),
                  _SolutionFields(edit, img),
                ],
                () => images.remove(img),
                open: img['i'] == '',
              ),
          Wrap(
            children: [
              _AddButton(
                edit,
                'Изображение',
                () => (block['images'] ??= <dynamic>[]).add(<String, dynamic>{
                  'i': '',
                }),
              ),
              if (imagePaths.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: 'Выбрать загруженное изображение',
                  onSelected: (path) => edit(
                    () => (block['images'] ??= <dynamic>[]).add(
                      <String, dynamic>{'i': path},
                    ),
                  ),
                  itemBuilder: (_) => [
                    for (final path in imagePaths)
                      PopupMenuItem(value: path, child: Text(path)),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Из загруженных'),
                  ),
                ),
              if (images == null || images.isEmpty)
                _AddButton(
                  edit,
                  'Серия по шаблону',
                  () => block['images'] = <String, dynamic>{
                    'pattern': ['img/%d.png'],
                    'answers': <String, dynamic>{},
                  },
                ),
            ],
          ),
        ],
      ],
      remove,
      open: index == 0 || questions.length == 1 && questions.first['q'] == '',
    );
  }
}
