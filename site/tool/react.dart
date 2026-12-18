import 'dart:io';
import 'dart:isolate';

Future<void> main() async {
  final uri = await Isolate.resolvePackageUri(
    Uri.parse('package:react/react_with_react_dom_prod.js'),
  );
  await File.fromUri(uri!).copy('build/dist/react.js');
}
