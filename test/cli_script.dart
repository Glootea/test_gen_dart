import 'dart:io';

List<String> cliScript([String? renderer]) {
  final kernel = switch (renderer) {
    null => Platform.environment['TEST_GEN_CLI'],
    'typst' => Platform.environment['TEST_GEN_TYPST_CLI'],
    _ => null,
  };
  if (kernel != null) return [File(kernel).absolute.path];
  return [
    if (renderer != null) '-DRENDERER=$renderer',
    File('bin/test_gen.dart').absolute.path,
  ];
}
