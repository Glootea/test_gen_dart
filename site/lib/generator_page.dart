import 'package:material_ui/material_ui.dart';

import 'configuration_section.dart';
import 'drop.dart';
import 'editor.dart';
import 'generator_controller.dart';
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
  final controller = GeneratorController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        return FileDropArea(
          busy: controller.busy,
          onDrop: controller.drop,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: AbsorbPointer(
                  absorbing: controller.busy,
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
                        'Файлы обрабатываются локально в браузере.',
                        style: theme.textTheme.bodySmall,
                      ),
                      ConfigurationSection(controller),
                      if (controller.draft case final draft?) ...[
                        Section('Структура теста', [
                          TestTree(
                            data: draft.data,
                            imagePaths: controller.imagePaths,
                            changed: controller.edited,
                          ),
                        ]),
                        PdfSettings(controller),
                        _ExportActions(controller),
                      ],
                      if (controller.busy) const LinearProgressIndicator(),
                      if (controller.error case final message?)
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

final class const _ExportActions(final GeneratorController controller)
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
            controller.flags['both']! ? 'Скачать оба PDF' : 'Скачать PDF',
          ),
        ),
        for (final name in controller.output.keys)
          TextButton(
            onPressed: () => controller.saveAgain(name),
            child: Text('Скачать ещё раз · $name'),
          ),
      ],
    ),
  );
}
