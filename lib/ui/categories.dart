import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'common.dart';

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Builder(builder: (context) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Categories'),
            bottom: const TabBar(tabs: [Tab(text: 'Expense'), Tab(text: 'Income')]),
          ),
          body: const TabBarView(
            children: [_CategoryList(type: TxnType.expense), _CategoryList(type: TxnType.income)],
          ),
          floatingActionButton: FloatingActionButton.extended(
            icon: const Icon(Icons.add),
            label: const Text('New category'),
            onPressed: () {
              final tab = DefaultTabController.of(context).index;
              editCategory(context, type: tab == 0 ? TxnType.expense : TxnType.income);
            },
          ),
        );
      }),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({required this.type});

  final TxnType type;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final cats = store.categories.where((c) => c.type == type).toList();
    final monthStart = DateTime(DateTime.now().year, DateTime.now().month);
    final spent = <String, double>{};
    for (final t in store.txns) {
      if (t.date.isBefore(monthStart)) break;
      if (t.categoryId != null) spent[t.categoryId!] = (spent[t.categoryId!] ?? 0) + t.amount;
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: cats.length,
      onReorderItem: (a, b) => store.reorderCategories(type, a, b),
      itemBuilder: (context, i) {
        final c = cats[i];
        return ListTile(
          key: ValueKey(c.id),
          leading: Opacity(
            opacity: c.archived ? 0.4 : 1,
            child: IconBubble(icon: iconFor(c.icon), color: Color(c.color)),
          ),
          title: Text(c.name, style: c.archived ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
          subtitle: Text(c.archived ? 'Hidden' : 'This month: ${money(store, spent[c.id] ?? 0)}'),
          trailing: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
          onTap: () => editCategory(context, existing: c, type: type),
        );
      },
    );
  }
}

/// Opens the category editor. Returns the saved category, or null.
Future<Category?> editCategory(BuildContext context, {Category? existing, required TxnType type}) {
  return showModalBottomSheet<Category>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _CategoryEditor(existing: existing, type: type),
  );
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({this.existing, required this.type});

  final Category? existing;
  final TxnType type;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late String _icon = widget.existing?.icon ?? 'other';
  late int _color = widget.existing?.color ?? kColors[DateTime.now().millisecond % kColors.length];
  late TxnType _type = widget.existing?.type ?? widget.type;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final store = StoreScope.read(context);
    final c = widget.existing ?? Category(id: newId(), name: name, type: _type, icon: _icon, color: _color);
    c
      ..name = name
      ..icon = _icon
      ..color = _color
      ..type = _type;
    store.upsertCategory(c);
    Navigator.pop(context, c);
  }

  Future<void> _delete() async {
    final store = StoreScope.read(context);
    final c = widget.existing!;
    final nav = Navigator.of(context);
    if (store.categoryInUse(c)) {
      final hide = await confirm(context, 'Category in use',
          '"${c.name}" has transactions. Hide it instead? Past transactions keep the category.',
          ok: c.archived ? 'Show again' : 'Hide');
      if (hide) {
        c.archived = !c.archived;
        store.changed();
        nav.pop();
      }
      return;
    }
    if (await confirm(context, 'Delete category?', 'Delete "${c.name}"?')) {
      store.deleteCategory(c);
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(icon: iconFor(_icon), color: Color(_color), size: 52, selected: true),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: widget.existing == null,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Category name'),
                    onSubmitted: (_) => _save(),
                  ),
                ),
              ],
            ),
            if (widget.existing == null) ...[
              const SizedBox(height: 16),
              SegmentedButton<TxnType>(
                segments: const [
                  ButtonSegment(value: TxnType.expense, label: Text('Expense')),
                  ButtonSegment(value: TxnType.income, label: Text('Income')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
            ],
            const SizedBox(height: 16),
            Text('Colour', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            ColorPickerRow(value: _color, onChanged: (c) => setState(() => _color = c)),
            const SizedBox(height: 16),
            Text('Icon', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in kIcons.entries)
                  GestureDetector(
                    onTap: () => setState(() => _icon = e.key),
                    child: IconBubble(icon: e.value, color: Color(_color), size: 42, selected: e.key == _icon),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.existing != null)
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(widget.existing!.archived ? 'Show / delete' : 'Delete'),
                  ),
                const Spacer(),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
