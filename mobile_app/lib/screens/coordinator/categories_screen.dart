import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../../services/data_sync.dart';

/// Coordinator: categories CRUD — icon picker grid + colour picker, active switch,
/// delete (blocked with a clear message when internships use the category).
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> with AutoRefresh {
  late Future<List<Category>> _future = Repo.categories();

  @override
  Future<void> reloadData() async {
    final f = Repo.categories();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _form([Category? c]) async {
    final body = await showAppSheet<Map<String, dynamic>>(context, builder: (_) => _CategoryForm(initial: c));
    if (body == null || !mounted) return;
    final ok = await runAction(context, () => c == null ? Repo.createCategory(body) : Repo.updateCategory(c.id, body));
    if (ok) refresh();
  }

  Future<void> _toggle(Category c) async {
    if (await runAction(context, () => Repo.updateCategory(c.id, {'is_active': c.isActive ? 0 : 1}))) refresh();
  }

  Future<void> _delete(Category c) async {
    final ok = await confirm(
      context,
      'Delete "${c.name}"?',
      'This cannot be undone. A category that is used by internships cannot be deleted — deactivate it instead.',
      destructive: true,
      confirmLabel: 'Delete',
      icon: Icons.delete_forever_rounded,
    );
    if (!ok || !mounted) return;
    if (await runAction(context, () => Repo.deleteCategory(c.id))) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _form(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add category'),
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<List<Category>>(
          future: _future,
          onRetry: refresh,
          builder: (list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.category_outlined,
                title: 'No categories',
                message: 'Add the first category so companies can classify their vacancies.',
                action: FilledButton.icon(
                    onPressed: () => _form(), icon: const Icon(Icons.add_rounded), label: const Text('Add category')),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final c = list[i];
                return Opacity(
                  opacity: c.isActive ? 1 : 0.6,
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                      onTap: () => _form(c),
                      leading: CategoryIconBox(icon: c.icon, color: c.color, size: 46),
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${c.openInternships} open internship(s)${c.isActive ? '' : ' · inactive'}',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Category actions',
                        onSelected: (v) => switch (v) {
                          'edit' => _form(c),
                          'toggle' => _toggle(c),
                          _ => _delete(c),
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                              value: 'edit',
                              child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'), dense: true)),
                          PopupMenuItem(
                            value: 'toggle',
                            child: ListTile(
                              leading: Icon(c.isActive ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              title: Text(c.isActive ? 'Deactivate' : 'Activate'),
                              dense: true,
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              leading: Icon(Icons.delete_outline_rounded, color: cs.error),
                              title: Text('Delete', style: TextStyle(color: cs.error)),
                              dense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ).staggered(i);
              },
            );
          },
        ),
      ),
    );
  }
}

class _CategoryForm extends StatefulWidget {
  final Category? initial;
  const _CategoryForm({this.initial});

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late String _icon = widget.initial?.icon ?? 'work';
  late String _color = (widget.initial?.color ?? CategoryPalette.hex(CategoryPalette.it)).toUpperCase();
  late bool _active = widget.initial?.isActive ?? true;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = categoryColor(_color);
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: widget.initial == null ? 'New category' : 'Edit category',
            icon: categoryIcon(_icon),
            color: color,
          ),
          // live preview
          Center(
            child: Column(children: [
              CategoryIconBox(icon: _icon, color: _color, size: 64, solid: true),
              const SizedBox(height: 6),
              ValueListenableBuilder(
                valueListenable: _name,
                builder: (_, v, __) => Pill(v.text.trim().isEmpty ? 'Category name' : v.text.trim(), color: color),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          AppField(
            controller: _name,
            label: 'Name',
            icon: Icons.label_outline_rounded,
            required: true,
            maxLength: 80,
            validator: (v) => (v ?? '').trim().length < 2 ? 'Name must be at least 2 characters' : null,
          ),
          const Text('Icon', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in categoryIcons.entries)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _icon = e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _icon == e.key ? color : categoryTint(context, color),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(e.value, color: _icon == e.key ? Colors.white : color),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          const Text('Colour', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final c in CategoryPalette.picker)
              Builder(builder: (_) {
                final hex = CategoryPalette.hex(c);
                final selected = hex == _color;
                return Semantics(
                  button: true,
                  selected: selected,
                  label: 'Colour $hex',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = hex),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: selected ? cs.onSurface : Colors.transparent, width: 3),
                      ),
                      child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
                    ),
                  ),
                );
              }),
          ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _active,
            onChanged: (v) => setState(() => _active = v),
            title: const Text('Active'),
            subtitle: const Text('Inactive categories are hidden from students and companies.'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              Navigator.pop(context, {'name': _name.text.trim(), 'icon': _icon, 'color': _color, 'is_active': _active ? 1 : 0});
            },
            icon: const Icon(Icons.save_rounded),
            label: Text(widget.initial == null ? 'Add category' : 'Save changes'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
