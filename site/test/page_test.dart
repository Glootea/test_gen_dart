@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_gen_web/main.dart';

Future<void> waitForWorker(WidgetTester tester) async {
  // Web Worker messaging completes outside Flutter's fake clock.
  await tester.pump();
  for (
    var i = 0;
    i < 500 && find.byType(LinearProgressIndicator).evaluate().isNotEmpty;
    i++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  testWidgets('Создание теста в браузере без загрузки файла', (tester) async {
    await tester.pumpWidget(const GeneratorApp());
    await tester.tap(find.text('Создать тест'));
    await waitForWorker(tester);
    await tester.pumpAndSettle();
    expect(find.text('Структура теста'), findsOneWidget);
    expect(find.text('Скачать JSON'), findsOneWidget);
    expect(find.text('Скачать PDF'), findsOneWidget);
  });

  testWidgets('Смена темы на узком экране сохраняет введённый текст', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(340, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const GeneratorApp());
    await tester.tap(find.text('Создать тест'));
    await waitForWorker(tester);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Физика');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    for (final (label, brightness) in [
      ('Тёмная', Brightness.dark),
      ('Светлая', Brightness.light),
    ]) {
      final menu = find.byTooltip('Тема оформления');
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      final theme = Theme.of(tester.element(find.byType(Scaffold)));
      expect(theme.brightness, brightness);
      expect(find.text('Физика'), findsOneWidget);
      final remove = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.delete_outline).first,
      );
      expect(remove.color, theme.colorScheme.error);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Перетаскивание JSON с изображением и добавление второго файла', (
    tester,
  ) async {
    await tester.pumpWidget(const GeneratorApp());
    final transfer = web.DataTransfer();
    transfer.items.add(
      web.File(
        ['{"blocks":[{"count":1,"questions":["Первый"]}]}'.toJS].toJS,
        'a.json',
      ),
    );
    transfer.items.add(web.File(<JSAny>[].toJS, 'a.svg'));
    bool send(String type, web.DataTransfer data) => web.window.dispatchEvent(
      web.DragEvent(
        type,
        web.DragEventInit(dataTransfer: data, cancelable: true),
      ),
    );
    expect(send('dragover', transfer), isFalse);
    await tester.pump();
    expect(find.text('Отпустите файлы или папку'), findsOneWidget);
    expect(send('drop', transfer), isFalse);
    await waitForWorker(tester);
    expect(find.text('a.json'), findsOneWidget);
    expect(find.text('Загружено изображений: 1'), findsOneWidget);
    final more = web.DataTransfer();
    more.items.add(web.File(<JSAny>[].toJS, 'b.png'));
    send('drop', more);
    await tester.pumpAndSettle();
    expect(find.text('1. Первый'), findsOneWidget);
    expect(find.text('Загружено изображений: 2'), findsOneWidget);
    expect(find.text('Из загруженных'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(send('dragover', more), isTrue);
  });
}
