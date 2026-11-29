import 'package:material_ui/material_ui.dart';

class const HomeMapSelectionScope({
  required final VoidCallback clearSelection,
  required super.child,
  super.key,
}) extends InheritedWidget {
  static HomeMapSelectionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeMapSelectionScope>();

  @override
  bool updateShouldNotify(HomeMapSelectionScope oldWidget) =>
      clearSelection != oldWidget.clearSelection;
}
