import 'dart:js_interop';

import 'package:generator/editor.dart';
import 'package:generator/theme.dart';
import 'package:generator/manager.dart';
import 'package:generator/tree.dart' as tree;
import 'package:over_react/over_react.dart';
import 'package:react/react_dom.dart' as react;
import 'package:web/web.dart' as web;

import 'browser_io.dart';
import 'drop.dart';

void main() {
  final manager = GeneratorManager(BrowserIO());
  final theme = ThemeManager();
  theme.stream.listen(
    (mode) =>
        web.document.documentElement!.setAttribute('data-theme', mode.name),
  );
  final page = Page(manager, theme);
  final root = web.document.getElementById('app')!;
  void render(GeneratorState state) => react.render(page.view(state), root);
  manager.stream.listen(render);
  render(manager.state);
  final overlay = web.document.getElementById('drop') as web.HTMLElement;
  for (final type in ['dragover', 'dragleave', 'drop']) {
    web.window.addEventListener(
      type,
      ((web.DragEvent event) {
        event.preventDefault();
        overlay.toggleAttribute('hidden', type != 'dragover');
        if (type == 'drop' && !manager.state.busy) {
          final transfer = event.dataTransfer!;
          // DataTransfer is readable only while handling the browser event.
          final files = droppedFiles(transfer);
          manager.importFiles(() => files);
        }
      }).toJS,
    );
  }
}

final class Page(
  final GeneratorManager<web.File> manager,
  final ThemeManager theme,
) extends tree.TreeView<ReactElement> {
  @override
  void edit(tree.Action action) {
    manager.edit(action);
  }

  @override
  ReactElement button(String title, tree.Action action, {String style = ''}) =>
      (Dom.button()
        ..className = style
        ..onClick = (_) => action())(title);

  ReactElement textField(
    String title,
    String value,
    void Function(String) update, {
    bool multiline = false,
  }) => Dom.label()(
    title,
    ((multiline ? Dom.textarea() : Dom.input())
      ..defaultValue = value
      ..onChange = (e) => update(e.target.value))(),
  );

  @override
  ReactElement input(
    Json item,
    String key,
    String title,
    String value,
    bool multiline,
    void Function(String) update,
  ) => textField(title, value, update, multiline: multiline);

  ReactElement select(
    String title,
    List<String> items,
    String current,
    void Function(String) change,
  ) =>
      (Dom.select()
        ..title = title
        ..value = current
        ..onChange = (e) => change(e.target.value))([
        if (current.isEmpty) (Dom.option()..value = '')(title),
        for (final item in items)
          (Dom.option()
            ..key = item
            ..value = item)(item),
      ]);
  @override
  ReactElement choose(List<String> paths, void Function(String) add) =>
      select('Из загруженных', paths, '', (s) {
        if (s.isNotEmpty) add(s);
      });

  @override
  ReactElement node(
    Json item,
    String title,
    tree.NodeKind kind,
    List<ReactElement> children,
    tree.Action? remove,
    bool open,
  ) => (Dom.details()
    ..key = identityHashCode(item)
    ..open = _initialOpen[item] ??=
        open)(Dom.summary()(title, removeButton(remove)), children);

  final _initialOpen = Expando<bool>();
  ReactElement? removeButton(tree.Action? remove) => remove == null
      ? null
      : (Dom.button()
          ..className = 'delete'
          ..onClick = (e) {
            e.preventDefault();
            remove();
          })('Удалить');

  ReactElement view(GeneratorState s) => Dom.main()([
    Dom.header()(
      Dom.h1()('Генератор вариантов PDF'),
      (Dom.select()
        ..title = 'Тема оформления'
        ..onChange = (e) => theme.select(e.target.value))([
        for (final e in Appearance.values)
          (Dom.option()
            ..key = e.name
            ..value = e.name)(e.label),
      ]),
    ),
    Dom.p()('Файлы обрабатываются локально в браузере.'),
    (Dom.fieldset()..disabled = s.busy)([
      Dom.section()([
        Dom.h2()('Конфигурация'),
        Dom.p()('Перетащите JSON, изображения или папку в окно.'),
        button('Создать тест', manager.create, style: 'primary'),
        button('Выбрать JSON', () => manager.pick(false)),
        button('Выбрать папку', () => manager.pick(true)),
        if (s.imagePaths.isNotEmpty)
          Dom.p()('Загружено изображений: ${s.imagePaths.length}'),
        if (s.selected != null)
          s.configs.length == 1
              ? Dom.p()(s.selected)
              : select('Файл', s.configs, s.selected!, manager.select),
      ]),
      if (s.draft case final draft?)
        (Dom.div()..key = identityHashCode(draft))([
          Dom.section()(
            Dom.h2()('Структура теста'),
            this.tree(draft.data, s.imagePaths),
          ),
          Dom.section()(
            Dom.h2()('Параметры PDF'),
            (Dom.div()..className = 'grid')([
              for (final e in GeneratorManager.labels.entries)
                if (e.key != 'maxPagesPerVariant' || s.flags['limit']!)
                  textField(
                    e.value,
                    s.values[e.key]!,
                    (v) => manager.updateValue(e.key, v),
                  ),
            ]),
            (Dom.div()..className = 'grid flags')([
              for (final (name, title, description) in GeneratorManager.options)
                if (name != 'showAnswer' || !s.flags['both']!)
                  (Dom.label()..key = name)(
                    (Dom.input()
                      ..type = 'checkbox'
                      ..checked = s.flags[name]!
                      ..onChange = (_) =>
                          manager.updateFlag(name, !s.flags[name]!))(),
                    Dom.span()(title, Dom.small()(description)),
                  ),
            ]),
          ),
          Dom.footer()([
            button('Скачать JSON', manager.exportJson),
            button(
              s.flags['both']! ? 'Скачать оба PDF' : 'Скачать PDF',
              manager.generate,
              style: 'primary',
            ),
            for (final name in s.output.keys)
              button('Скачать ещё раз · $name', () => manager.saveAgain(name)),
          ]),
        ]),
    ]),
    if (s.busy) Dom.progress()(),
    if (s.error != null) (Dom.p()..role = 'alert')(s.error),
  ]);
}
