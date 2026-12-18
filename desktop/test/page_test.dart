import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:test_gen_desktop/main.dart';

void main() {
  testWidgets('Создание теста без загрузки файла', (tester) async {
    await tester.pumpWidget(const GeneratorApp());
    await tester.tap(find.text('Создать тест'));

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
      await tester.tapAt(tester.getCenter(find.text(label)));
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
}
