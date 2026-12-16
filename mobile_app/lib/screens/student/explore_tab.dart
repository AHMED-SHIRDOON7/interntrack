import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'student_actions.dart';
import '../../services/data_sync.dart';

const kLocations = ['Mogadishu', 'Hargeisa', 'Garowe', 'Baidoa', 'Kismayo', 'Remote'];

/// Explore: search, category chips, filter bottom sheet (category, work type, location), sort.
class ExploreTab extends StatefulWidget {
  const ExploreTab({super.key});

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> with AutoRefresh {
  final _search = TextEditingController();
  List<Category> _categories = [];
  int? _categoryId;
  String? _workType;
  String? _location;
  String _sort = 'newest';
  late Future<List<Internship>> _future = _load();

  @override
  void initState() {
    super.initState();
    Repo.categories().then((c) {
      if (mounted) setState(() => _categories = c);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Internship>> _load() => Repo.internships(
        q: _search.text.trim(),
        categoryId: _categoryId,
        workType: _workType,
        location: _location,
        sort: _sort,
      );

  @override
  Future<void> reloadData() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  int get _activeFilters => [_categoryId, _workType, _location].where((x) => x != null).length;

  Future<void> _openFilters() async {
    int? cat = _categoryId;
    String? wt = _workType;
    String? loc = _location;
    final apply = await showAppSheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget group(String title, List<Widget> chips) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: chips),
                  ],
                ),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHeader(title: 'Filters', subtitle: 'Filter internships', icon: Icons.tune_rounded),
              group('Category', [
                for (final c in _categories)
                  ChoiceChip(
                    avatar: Icon(categoryIcon(c.icon), size: 16, color: cat == c.id ? Colors.white : categoryColor(c.color)),
                    label: Text(c.name),
                    selected: cat == c.id,
                    selectedColor: categoryColor(c.color),
                    labelStyle: cat == c.id ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w600) : null,
                    onSelected: (v) => setSheet(() => cat = v ? c.id : null),
                  ),
              ]),
              group('Work type', [
                for (final w in const ['onsite', 'remote', 'hybrid'])
                  ChoiceChip(
                    avatar: Icon(workTypeIcon(w), size: 16),
                    label: Text(workTypeLabel(w)),
                    selected: wt == w,
                    onSelected: (v) => setSheet(() => wt = v ? w : null),
                  ),
              ]),
              group('Location', [
                for (final l in kLocations)
                  ChoiceChip(label: Text(l), selected: loc == l, onSelected: (v) => setSheet(() => loc = v ? l : null)),
              ]),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setSheet(() {
                        cat = null;
                        wt = null;
                        loc = null;
                      }),
                      child: const Text('Clear'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(ctx, true),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Apply filters'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    if (apply == true) {
      _categoryId = cat;
      _workType = wt;
      _location = loc;
      refresh();
    }
  }

  Future<void> _open(Internship i) async {
    final changed = await StudentActions.openDetail(context, i, heroPrefix: 'explore');
    if (changed) refresh();
  }

  Future<void> _toggleSave(Internship i) async {
    final v = await StudentActions.toggleSave(context, i);
    if (v != null) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              Expanded(child: SearchField(controller: _search, hint: 'Search internships...', onSearch: refresh)),
              const SizedBox(width: 8),
              Badge(
                isLabelVisible: _activeFilters > 0,
                label: Text('$_activeFilters'),
                child: IconButton.filledTonal(tooltip: 'Filters', onPressed: _openFilters, icon: const Icon(Icons.tune_rounded)),
              ),
            ],
          ),
        ),
        // category chips
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _categoryId == null,
                  onSelected: (_) {
                    _categoryId = null;
                    refresh();
                  },
                ),
              ),
              for (final c in _categories)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(categoryIcon(c.icon), size: 16, color: _categoryId == c.id ? Colors.white : categoryColor(c.color)),
                    label: Text(c.name),
                    selected: _categoryId == c.id,
                    selectedColor: categoryColor(c.color),
                    labelStyle: _categoryId == c.id ? const TextStyle(color: Colors.white, fontWeight: FontWeight.w600) : null,
                    onSelected: (v) {
                      _categoryId = v ? c.id : null;
                      refresh();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: FutureView<List<Internship>>(
              future: _future,
              onRetry: refresh,
              builder: (list) {
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('${list.length} ${list.length == 1 ? 'internship' : 'internships'} found',
                                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Sort by',
                              initialValue: _sort,
                              onSelected: (v) {
                                _sort = v;
                                refresh();
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'newest', child: Text('Newest first')),
                                PopupMenuItem(value: 'deadline', child: Text('Closest deadline')),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.sort_rounded, size: 18, color: cs.primary),
                                  const SizedBox(width: 4),
                                  Text(_sort == 'newest' ? 'Newest' : 'Deadline',
                                      style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                                ]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (list.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          inline: true,
                          icon: Icons.search_off_rounded,
                          title: 'No results',
                          message: 'Try another keyword or clear the filters.',
                          action: _activeFilters > 0 || _search.text.isNotEmpty
                              ? OutlinedButton.icon(
                                  onPressed: () {
                                    _search.clear();
                                    _categoryId = null;
                                    _workType = null;
                                    _location = null;
                                    refresh();
                                  },
                                  icon: const Icon(Icons.filter_alt_off_rounded),
                                  label: const Text('Clear filters'),
                                )
                              : null,
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        sliver: SliverList.builder(
                          itemCount: list.length,
                          itemBuilder: (_, i) => InternshipCard(
                            internship: list[i],
                            heroPrefix: 'explore',
                            onTap: () => _open(list[i]),
                            onToggleSave: () => _toggleSave(list[i]),
                          ).staggered(i),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
