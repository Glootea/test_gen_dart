import 'dart:io';

final cliScript = File(
  Platform.environment['TEST_GEN_CLI'] ?? 'bin/test_gen.dart',
).absolute.path;
