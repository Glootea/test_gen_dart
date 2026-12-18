import 'package:material_ui/material_ui.dart';

import 'configuration_section.dart';
import 'desktop_io.dart';

import 'package:desktop_drop/desktop_drop.dart';

import 'editor.dart';

import 'package:generator/manager.dart';

import 'pdf_settings.dart';
import 'section.dart';
import 'theme.dart';

final class const GeneratorPage({
  super.key,
  required final ThemeMode mode,
  required final ValueChanged<ThemeMode> onThemeChanged,
}) extends StatefulWidget {
  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

final class _GeneratorPageState() extends State<GeneratorPage> {
  late final controller = GeneratorManager(
    DesktopIO(
      () async =>
          mounted &&
          (await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Заменить текущий тест?'),
                  content: const Text('Изменения не сохранены в JSON.'),
                  actions: [
                    for (final replace in [false, true])
                      TextButton(
                        onPressed: () => Navigator.pop(context, replace),
                        child: Text(replace ? 'Заменить' : 'Отмена'),
                      ),
                  ],
                ),
              ) ??
              false),
    ),
  );
  @override
  void dispose() {
    controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: StreamBuilder(
      stream: controller.stream,
      builder: (context, _) {
        final theme = Theme.of(context);
        return DropTarget(
          enable: !controller.state.busy,
          onDragDone: (details) => controller.importFiles(
            () => collectFiles(details.files.map((file) => file.path)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: AbsorbPointer(
                  absorbing: controller.state.busy,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Генератор вариантов PDF',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          ThemeMenu(widget.mode, widget.onThemeChanged),
                        ],
                      ),
                      Text(
                        'Файлы обрабатываются локально на компьютере.',
                        style: theme.textTheme.bodySmall,
                      ),
                      ConfigurationSection(controller),
                      if (controller.state.draft case final draft?) ...[
                        Section('Структура теста', [
                          TestTree(
                            data: draft.data,
                            imagePaths: controller.state.imagePaths,
                            changed: controller.edit,
                          ),
                        ]),
                        PdfSettings(controller),
                        _ExportActions(controller),
                      ],
                      if (controller.state.busy)
                        const LinearProgressIndicator(),
                      if (controller.state.error case final message?)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: SelectableText(
                            message,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

final class const _ExportActions(final GeneratorManager controller)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 6,
      children: [
        OutlinedButton.icon(
          onPressed: controller.exportJson,
          icon: const Icon(Icons.data_object),
          label: const Text('Скачать JSON'),
        ),
        FilledButton.icon(
          onPressed: controller.generate,
          icon: const Icon(Icons.download),
          label: Text(
            controller.state.flags['both']! ? 'Скачать оба PDF' : 'Скачать PDF',
          ),
        ),
        for (final name in controller.state.output.keys)
          TextButton(
            onPressed: () => controller.saveAgain(name),
            child: Text('Скачать ещё раз · $name'),
          ),
      ],
    ),
  );
}
