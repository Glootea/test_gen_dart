import 'package:test_gen_desktop/editor.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:generator/editor.dart';
import 'package:test_gen_core/test_gen_core.dart';

void main() {
  test('Сохранение серий без файлов и без потери краткой записи', () {
    const json =
        '''{"blocks":[{"count":1,"questions":["Вопрос"],"images":{"pattern":["img/%d.png"],"answers":{"1":"да","2":{"a":"нет","l":"url"}}}},{"count":1,"questions":[],"images":["a.png",{"i":["b","c"]}]}]}''';
    final draft = Draft.fromWorker(jsonDecode(json));
    expect(jsonDecode(draft.export({})), jsonDecode(json));
    expect(
      () =>
          const ReportParser(expandImageSequences: false)
              .parse(draft.export({'variantCount': 0}), defaultName: 'test'),
      throwsFormatException,
    );
    draft.data['blocks'][0]['images']['pattern'] = ['a'];
    expect(
      () =>
          const ReportParser(expandImageSequences: false)
              .parse(draft.export({}), defaultName: 'test'),
      throwsFormatException,
    );
  });

  testWidgets('Редактирование дерева и повторное открытие', (tester) async {
    final draft = Draft.fromWorker({
      'blocks': [newBlock()],
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, update) =>
                  TestTree(data: draft.data, changed: update),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'Дважды два?');
    await tester.enterText(find.byType(TextFormField).at(3), '4');
    await tester.pumpAndSettle();
    final add = find.text('Добавить блок');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(draft.data['blocks'], hasLength(2));
    final remove = find.byTooltip('Удалить · Блок 2 · вопросов 1');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    final saved = const ReportParser().parse(
      draft.export({'variantCount': 3}),
      defaultName: 'file',
    );
    expect(saved.variantCount, 3);
    expect(saved.blocks.single.questions.single.solution?.answer, '4');
    expect(saved.blocks.single.questions.single.text, 'Дважды два?');
  });
}
