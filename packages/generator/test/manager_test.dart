import 'dart:convert';
import 'dart:typed_data';

import 'package:generator/generation.dart';
import 'package:generator/manager.dart';
import 'package:test/test.dart';

class MemoryIO implements GeneratorIO<String> {
  final saved = <String, Uint8List>{};
  bool allowSave = true;
  @override
  Future<bool> confirm() async => false;
  @override
  Future<Map<String, String>> pick(bool folder) async => {};
  @override
  Future<String> read(String file) async => file;
  @override
  Future<Map<String, dynamic>> open(String text, String name) async =>
      openConfiguration(text, name);
  @override
  Future<void> validate(String text) async => validateConfiguration(text);
  @override
  Future<Map<String, Uint8List>> pdf(
    String path,
    String text,
    Map<String, String> files,
  ) async => {'out.pdf': Uint8List(4)};
  @override
  Future<bool> save(String name, Uint8List bytes) async {
    if (!allowSave) return false;
    saved[name] = bytes;
    return true;
  }
}

void main() {
  const json = '{"blocks":[{"count":1,"questions":["Первый"]}]}';
  late MemoryIO io;
  late GeneratorManager<String> manager;
  setUp(() {
    io = MemoryIO();
    manager = GeneratorManager(io);
    addTearDown(manager.close);
  });
  test(
    'Выбор файла, относительные пути и отмена замены после правки',
    () async {
      await manager.importFiles(
        () async => {'b.json': json, 'sub/a.json': json, 'sub/img/a.svg': ''},
      );
      expect(manager.state.selected, 'b.json');
      await manager.select('sub/a.json');
      expect(manager.state.imagePaths, ['img/a.svg']);
      await manager.updateValue('variantCount', '3');
      io.allowSave = false;
      await manager.exportJson();
      await manager.select('b.json');
      expect(manager.state.selected, 'sub/a.json');
      io.allowSave = true;
      await manager.exportJson();
      expect(jsonDecode(utf8.decode(io.saved['a.json']!))['variantCount'], 3);
      await manager.select('b.json');
      expect(manager.state.selected, 'b.json');
    },
  );
  test('Ошибки, параметры PDF и сброс результата при редактировании', () async {
    await manager.create();
    await manager.updateValue('fontSize', 'abc');
    await manager.generate();
    expect(manager.state.error, contains('Шрифт'));
    expect(manager.state.busy, isFalse);
    await manager.updateValue('fontSize', '10,5');
    await manager.generate();
    expect(manager.state.error, isNull);
    expect(manager.state.output.keys, ['out.pdf']);
    await manager.updateFlag('both', true);
    expect(manager.state.output, isEmpty);
  });
}
