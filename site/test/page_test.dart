@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:test/test.dart';
import 'package:web/web.dart' as web;

void main() {
  test(
    'React открывает редактор, принимает файлы и сохраняет состояние',
    () async {
      final frame = web.HTMLIFrameElement()..src = '../build/dist/index.html';
      final ready = frame.onLoad.first;
      web.document.body!.append(frame);
      addTearDown(() => frame.remove());
      await ready;
      final doc = frame.contentDocument!;
      Future<void> waitFor(String text) async {
        for (var i = 0; i < 200; i++) {
          if (doc.body!.textContent!.contains(text)) return;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        fail('Нет «$text». ${doc.body!.textContent}');
      }

      await waitFor('Создать тест');
      (doc.querySelector('button') as web.HTMLButtonElement).click();
      await waitFor('Скачать JSON');
      expect(doc.querySelector('canvas'), isNull);
      void drop(List<web.File> files) {
        final data = web.DataTransfer();
        for (final file in files) {
          data.items.add(file);
        }
        frame.contentWindow!.dispatchEvent(
          web.DragEvent(
            'drop',
            web.DragEventInit(dataTransfer: data, cancelable: true),
          ),
        );
      }

      drop([
        web.File(
          ['{"blocks":[{"count":1,"questions":["Первый"]}]}'.toJS].toJS,
          'a.json',
        ),
        web.File(<JSAny>[].toJS, 'a.svg'),
      ]);
      await waitFor('1. Первый');
      drop([web.File(<JSAny>[].toJS, 'b.png')]);
      await waitFor('Загружено изображений: 2');
      expect(doc.body!.textContent, contains('Из загруженных'));
      final both =
          doc.querySelector('input[type=checkbox]') as web.HTMLInputElement;
      final target = both.checked ? "Скачать PDF" : "Скачать оба PDF";
      both.click();
      await waitFor(target);
      expect(doc.body!.textContent, contains("1. Первый"));
    },
  );
}
