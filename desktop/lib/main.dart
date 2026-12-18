import 'package:generator/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'generator_page.dart';
import 'theme.dart';

void main() => runApp(const GeneratorApp());

final class const GeneratorApp({super.key}) extends StatefulWidget {
  @override
  State<GeneratorApp> createState() => _GeneratorAppState();
}

final class _GeneratorAppState() extends State<GeneratorApp> {
  final theme = ThemeManager();
  @override
  void dispose() {
    theme.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: theme.stream,
    builder: (context, _) {
      final mode = ThemeMode.values.byName(theme.state.name);
      return MaterialApp(
        title: 'Генератор вариантов PDF',
        debugShowCheckedModeBanner: false,
        theme: generatorTheme(Brightness.light),
        darkTheme: generatorTheme(Brightness.dark),
        themeMode: mode,
        home: GeneratorPage(
          mode: mode,
          onThemeChanged: (value) => theme.select(value.name),
        ),
      );
    },
  );
}
