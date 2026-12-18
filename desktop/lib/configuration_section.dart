import 'package:material_ui/material_ui.dart';

import 'package:generator/manager.dart';

import 'section.dart';

final class const ConfigurationSection(
  final GeneratorManager controller, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Section('Конфигурация', [
    const Text('Перетащите JSON, изображения или папку в окно.'),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        FilledButton.icon(
          onPressed: controller.create,
          icon: const Icon(Icons.add),
          label: const Text('Создать тест'),
        ),
        OutlinedButton.icon(
          onPressed: () => controller.pick(false),
          icon: const Icon(Icons.upload_file),
          label: const Text('Выбрать JSON'),
        ),
        OutlinedButton.icon(
          onPressed: () => controller.pick(true),
          icon: const Icon(Icons.folder_open),
          label: const Text('Выбрать папку'),
        ),
      ],
    ),
    if (controller.state.imagePaths.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Загружено изображений: ${controller.state.imagePaths.length}',
        ),
      ),
    if (controller.state.selected != null) ...[
      const SizedBox(height: 6),
      if (controller.state.configs.length == 1)
        Text(controller.state.selected!)
      else
        DropdownButton<String>(
          isExpanded: true,
          value: controller.state.selected,
          items: [
            for (final path in controller.state.configs)
              DropdownMenuItem(
                value: path,
                child: Text(path, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: controller.select,
        ),
    ],
  ]);
}
