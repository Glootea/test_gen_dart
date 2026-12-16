import 'dart:js_interop';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:test_gen_core/test_gen_core.dart' show Report;
import 'package:web/web.dart' as web;

import 'files.dart';
import 'render.dart';

void main() => runApp(
  MaterialApp(
    title: 'Генератор вариантов PDF',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff14675e),
      scaffoldBackgroundColor: const Color(0xfff3f6f5),
    ),
    home: const GeneratorPage(),
  ),
);

class GeneratorPage extends StatefulWidget {
  const GeneratorPage({super.key});
  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  Map<String, web.File> files = {};
  List<String> configs = [];
  Source? source;
  String? selected, error;
  bool busy = false;
  Map<String, Uint8List> output = {};
  Map<String, bool> flags = {};
  Map<String, String> values = {};

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      error = e is FormatException ? e.message : e.toString();
    } finally {
      setState(() {
        busy = false;
      });
    }
  }

  Future<void> pick(bool folder) => run(() async {
    final picked = await pickFiles(folder);
    if (picked.isEmpty) return;
    files = picked;
    configs =
        files.keys.where((s) => s.toLowerCase().endsWith('.json')).toList()
          ..sort();
    if (configs.isEmpty) {
      selected = null;
      source = null;
      output = {};
      throw const FormatException('В выбранной папке нет JSON.');
    }
    await load(configs.first);
  });

  Future<void> load(String path) async {
    selected = path;
    source = null;
    output = {};
    final input = Source(
      path,
      (await files[path]!.text().toDart).toDart,
      files,
    );
    final r = input.parse();
    flags = {
      'both': r.both,
      'showAnswer': r.showAnswer,
      'ansTable': r.ansTable,
      'showLink': r.showLink,
      'numberBaseSubscripts': r.numberBaseSubscripts,
      'isMultipage': r.isMultipage,
      'noConsecutiveRepeats': r.noConsecutiveRepeats,
      'limit': r.maxPagesPerVariant != null,
    };
    values = {
      'variantCount': '${r.variantCount}',
      'initialSeed': '${r.initialSeed}',
      'fontSize': '${r.fontSize}',
      'col': '${r.col}',
      'maxPagesPerVariant': '${r.maxPagesPerVariant ?? 1}',
    };
    source = input;
  }

  Report settings() {
    final options = <String, Object?>{...flags}..remove('limit');
    for (final e in values.entries) {
      if (e.key == 'maxPagesPerVariant' && !flags['limit']!) {
        options[e.key] = null;
        continue;
      }
      final value = e.value.replaceAll(',', '.');
      options[e.key] =
          switch (e.key) {
            'fontSize' || 'maxPagesPerVariant' => double.tryParse(value),
            _ => int.tryParse(value),
          } ??
          (throw FormatException('Проверьте поле «${labels[e.key]}».'));
    }
    return source!.parse(options);
  }

  Future<void> generate() => run(() async {
    output = {};
    await WidgetsBinding.instance.endOfFrame;
    final report = settings();
    output = await renderPdf(report, await source!.readImages(report));
    output.forEach(download);
  });

  static const labels = {
    'variantCount': 'Варианты',
    'initialSeed': 'Seed',
    'fontSize': 'Шрифт, пт',
    'col': 'Ответов в строке',
    'maxPagesPerVariant': 'Страниц на вариант',
  };
  Widget field(String key) => SizedBox(
    width: 168,
    child: TextFormField(
      key: ValueKey((source, key)),
      initialValue: values[key],
      decoration: InputDecoration(
        labelText: labels[key],
        border: const OutlineInputBorder(),
      ),
      onChanged: (v) => setState(() {
        values[key] = v;
        output = {};
      }),
    ),
  );

  Widget flag(String key, String title, String description) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(title),
    subtitle: Text(description),
    value: flags[key],
    onChanged: (v) => setState(() {
      flags[key] = v!;
      output = {};
    }),
  );

  Widget panel(List<Widget> children) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(top: 16),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: AbsorbPointer(
                absorbing: busy,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Генератор вариантов PDF',
                      style: style.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Файлы обрабатываются в браузере и остаются на вашем устройстве.',
                    ),
                    panel([
                      Text('Конфигурация', style: style.titleLarge),
                      const SizedBox(height: 8),
                      const Text(
                        'Выберите JSON или всю папку, если в заданиях есть изображения.',
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: () => pick(false),
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Выбрать JSON'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => pick(true),
                            icon: const Icon(Icons.folder_open),
                            label: const Text('Выбрать папку'),
                          ),
                        ],
                      ),
                      if (selected != null) ...[
                        const SizedBox(height: 16),
                        if (configs.length == 1)
                          Text(selected!)
                        else
                          DropdownButton<String>(
                            isExpanded: true,
                            value: selected,
                            items: [
                              for (final path in configs)
                                DropdownMenuItem(
                                  value: path,
                                  child: Text(
                                    path,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (path) => run(() => load(path!)),
                          ),
                      ],
                    ]),
                    if (source != null)
                      panel([
                        Text('Параметры PDF', style: style.titleLarge),
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 12,
                          runSpacing: 16,
                          children: [
                            for (final k in labels.keys)
                              if (k != 'maxPagesPerVariant') field(k),
                          ],
                        ),
                        const SizedBox(height: 12),
                        flag(
                          'both',
                          'Две версии',
                          'Скачать задания и отдельную копию с ответами (‑ans.pdf).',
                        ),
                        if (!flags['both']!)
                          flag(
                            'showAnswer',
                            'Показать ответы',
                            'Добавить таблицу с ответами в каждый вариант.',
                          ),
                        flag(
                          'ansTable',
                          'Бланк ответов',
                          'Оставить пустые ячейки для записи ответов.',
                        ),
                        flag(
                          'showLink',
                          'Ссылки на задания',
                          'Печатать ссылки из конфигурации.',
                        ),
                        flag(
                          'numberBaseSubscripts',
                          'Индексы и степени',
                          'Показывать основание системы счисления снизу, степень сверху.',
                        ),
                        flag(
                          'noConsecutiveRepeats',
                          'Без повторов подряд',
                          'Исключить одинаковые задания в соседних вариантах.',
                        ),
                        flag(
                          'isMultipage',
                          'С новой страницы',
                          'Начинать каждый вариант на новом листе и разрешить переносы.',
                        ),
                        flag(
                          'limit',
                          'Ограничить объём',
                          'Можно указать долю страницы, например 0,5.',
                        ),
                        if (flags['limit']!)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: field('maxPagesPerVariant'),
                          ),
                        const Divider(height: 28),
                        FilledButton.icon(
                          onPressed: generate,
                          icon: const Icon(Icons.download),
                          label: Text(
                            flags['both']! ? 'Скачать оба PDF' : 'Скачать PDF',
                          ),
                        ),
                        for (final file in output.entries)
                          TextButton(
                            onPressed: () => download(file.key, file.value),
                            child: Text('Скачать ещё раз · ${file.key}'),
                          ),
                      ]),
                    if (busy) const LinearProgressIndicator(),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: SelectableText(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
