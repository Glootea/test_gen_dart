import 'package:material_ui/material_ui.dart';

import 'package:generator/manager.dart';

import 'section.dart';

final class const PdfSettings(final GeneratorManager controller, {super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const labels = GeneratorManager.labels;
    final flags = controller.state.flags;
    return Section('Параметры PDF', [
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [
          for (final k in labels.keys)
            if (k != 'maxPagesPerVariant')
              _SettingField(
                key: ValueKey((controller.state.draft, k)),
                label: labels[k]!,
                value: controller.state.values[k]!,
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
              for (final (name, title, description) in GeneratorManager.options)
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
            key: ValueKey((controller.state.draft, 'maxPagesPerVariant')),
            label: labels['maxPagesPerVariant']!,
            value: controller.state.values['maxPagesPerVariant']!,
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
