import 'package:yx_state/yx_state.dart';

enum Appearance {
  system('Системная'),
  light('Светлая'),
  dark('Тёмная');

  const Appearance(this.label);
  final String label;
}

final class ThemeManager extends StateManager<Appearance> {
  ThemeManager() : super(Appearance.system);
  Future<void> select(String name) =>
      handle((emit) async => emit(Appearance.values.byName(name)));
}
