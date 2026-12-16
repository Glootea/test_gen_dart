import 'package:material_ui/material_ui.dart';

import 'generator_controller.dart';
import 'section.dart';

final class const PdfSettings(final GeneratorController controller, {super.key})
    extends StatelessWidget {
  static const _options = [
    (
      'both',
      'Две версии',
      'Скачать задания и отдельную копию с ответами (‑ans.pdf).',
    ),
    (
      'showAnswer',
      'Показать ответы',
      'Добавить ответы всех вариантов в конец PDF. Номера заданий и ответов работают как ссылки.',
    ),
    ('ansTable', 'Бланк ответов', 'Оставить пустые ячейки для записи ответов.'),
    ('showLink', 'Ссылки на задания', 'Печатать ссылки из конфигурации.'),
    (
      'numberBaseSubscripts',
      'Индексы и степени',
      'Показывать основание системы счисления снизу, степень сверху.',
    ),
    (
      'noConsecutiveRepeats',
      'Без повторов подряд',
      'Исключить одинаковые задания в соседних вариантах.',
    ),
    (
      'isMultipage',
      'С новой страницы',
      'Начинать каждый вариант на новом листе и разрешить переносы.',
    ),
    ('limit', 'Ограничить объём', 'Можно указать долю страницы, например 0,5.'),
  ];

  @override
  Widget build(BuildContext context) {
    const labels = GeneratorController.labels;
    final flags = controller.flags;
    return Section('Параметры PDF', [
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [
          for (final k in labels.keys)
            if (k != 'maxPagesPerVariant')
              _SettingField(
                key: ValueKey((controller.draft, k)),
                label: labels[k]!,
                value: controller.values[k]!,
                onChanged: (v) => controller.updateValue(k, v),
              ),
        ],
      ),
      const SizedBox(height: 4),
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns =
              width >= 640 && MediaQuery.textScalerOf(context).scale(14) <= 17
              ? 2
              : 1;
          return Wrap(
            spacing: 12,
            children: [
              for (final (name, title, description) in _options)
                if (name != 'showAnswer' || !flags['both']!)
                  SizedBox(
                    width: columns == 1 ? width : (width - 12) / 2,
                    child: _SettingFlag(
                      title: title,
                      description: description,
                      value: flags[name]!,
                      onChanged: (v) => controller.updateFlag(name, v),
                    ),
                  ),
            ],
          );
        },
      ),
      if (flags['limit']!)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: _SettingField(
            key: ValueKey((controller.draft, 'maxPagesPerVariant')),
            label: labels['maxPagesPerVariant']!,
            value: controller.values['maxPagesPerVariant']!,
            onChanged: (v) => controller.updateValue('maxPagesPerVariant', v),
          ),
        ),
    ]);
  }
}

final class const _SettingField({
  super.key,
  required final String label,
  required final String value,
  required final ValueChanged<String> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 164,
    child: TextFormField(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: onChanged,
    ),
  );
}

final class const _SettingFlag({
  required final String title,
  required final String description,
  required final bool value,
  required final ValueChanged<bool> onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CheckboxListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(title, style: Theme.of(context).textTheme.labelLarge),
    subtitle: Text(description),
    value: value,
    onChanged: (v) => onChanged(v!),
  );
}
