import 'package:material_ui/material_ui.dart';

ThemeData generatorTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff00685c),
        brightness: brightness,
        contrastLevel: 0.2,
      ).copyWith(
        surface: dark ? const Color(0xff1a2425) : Colors.white,
        error: dark ? const Color(0xffff8585) : const Color(0xffbc2029),
      );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: dark
        ? const Color(0xff0e1516)
        : const Color(0xffedf2f2),
    visualDensity: VisualDensity.compact,
    inputDecorationTheme: const InputDecorationThemeData(
      isDense: true,
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 11),
    ),
    listTileTheme: const ListTileThemeData(
      dense: true,
      minLeadingWidth: 20,
      horizontalTitleGap: 8,
      minVerticalPadding: 4,
    ),
  );
}

final class const ThemeMenu(
  final ThemeMode mode,
  final ValueChanged<ThemeMode> onChanged, {
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => PopupMenuButton<ThemeMode>(
    tooltip: 'Тема оформления',
    initialValue: mode,
    onSelected: onChanged,
    icon: Icon(switch (mode) {
      ThemeMode.system => Icons.brightness_auto_outlined,
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.dark => Icons.dark_mode_outlined,
    }),
    itemBuilder: (_) => [
      for (final entry in const {
        ThemeMode.system: 'Системная',
        ThemeMode.light: 'Светлая',
        ThemeMode.dark: 'Тёмная',
      }.entries)
        CheckedPopupMenuItem(
          value: entry.key,
          checked: mode == entry.key,
          child: Text(entry.value),
        ),
    ],
  );
}
