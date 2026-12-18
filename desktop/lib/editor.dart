import 'package:material_ui/material_ui.dart';
import 'package:generator/editor.dart';
import 'package:generator/tree.dart' as tree;

final class const TestTree({
  super.key,
  required final Json data,
  final List<String> imagePaths = const [],
  required final ValueChanged<VoidCallback> changed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: _Controls(changed).tree(data, imagePaths),
  );
}

final class _Controls(final ValueChanged<VoidCallback> changed)
    extends tree.TreeView<Widget> {
  @override
  void edit(VoidCallback action) {
    changed(action);
  }

  @override
  Widget input(
    Json item,
    String key,
    String title,
    String value,
    bool multiline,
    ValueChanged<String> update,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: TextFormField(
      key: ValueKey((item, key)),
      initialValue: value,
      maxLines: multiline ? null : 1,
      decoration: InputDecoration(
        labelText: title,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: update,
    ),
  );
  @override
  Widget button(String title, VoidCallback action) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: action,
      icon: const Icon(Icons.add),
      label: Text(title),
    ),
  );
  @override
  Widget choose(List<String> paths, ValueChanged<String> add) =>
      PopupMenuButton<String>(
        tooltip: 'Выбрать загруженное изображение',
        onSelected: add,
        itemBuilder: (_) => [
          for (final path in paths)
            PopupMenuItem(value: path, child: Text(path)),
        ],
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Из загруженных'),
        ),
      );
  @override
  Widget node(
    Json item,
    String title,
    tree.NodeKind kind,
    List<Widget> children,
    VoidCallback? remove,
    bool open,
  ) => Builder(
    key: ObjectKey(item),
    builder: (context) => ExpansionTile(
      initiallyExpanded: open,
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(left: 10, bottom: 4),
      leading: Icon(switch (kind) {
        tree.NodeKind.block => Icons.folder_outlined,
        tree.NodeKind.question => Icons.help_outline,
        tree.NodeKind.image => Icons.image_outlined,
        tree.NodeKind.series => Icons.photo_library_outlined,
        tree.NodeKind.answer => Icons.tag,
      }, size: 20),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: remove == null
          ? null
          : IconButton(
              tooltip: 'Удалить · $title',
              color: Theme.of(context).colorScheme.error,
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: remove,
            ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}
