import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../student/internship_detail_screen.dart';
import '../../services/data_sync.dart';

/// Coordinator: every internship (open, closed, expired) — search, filter and
/// Feature / Unfeature (featured vacancies appear in the students' home carousel).
class InternshipsAdminScreen extends StatefulWidget {
  const InternshipsAdminScreen({super.key});

  @override
  State<InternshipsAdminScreen> createState() => _InternshipsAdminScreenState();
}

class _InternshipsAdminScreenState extends State<InternshipsAdminScreen> with AutoRefresh {
  static const _filters = ['all', 'featured', 'open', 'closed'];
  String _filter = 'all';
  final _search = TextEditingController();
  late Future<List<Internship>> _future = _fetch();

  Future<List<Internship>> _fetch() => Repo.coordinatorInternships(
        q: _search.text.trim(),
        status: _filter == 'open' || _filter == 'closed' ? _filter : null,
        featuredOnly: _filter == 'featured',
      );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Future<void> reloadData() async {
    final f = _fetch();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _feature(Internship i) async {
    if (await runAction(context, () => Repo.featureInternship(i.id, !i.isFeatured))) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Internships')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchField(controller: _search, hint: 'Title, company, location…', onSearch: refresh),
        ),
        FilterBar(
          values: _filters,
          selected: _filter,
          labelOf: (s) => s == 'all' ? 'All' : (s == 'featured' ? 'Featured' : statusLabel(s)),
          onSelected: (s) {
            _filter = s;
            refresh();
          },
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: FutureView<List<Internship>>(
              future: _future,
              onRetry: refresh,
              builder: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                      icon: Icons.work_off_outlined, title: 'No internships', message: 'No internships match this filter.');
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, k) {
                    final i = list[k];
                    final st = i.isOpen && i.isExpired ? 'expired' : i.status;
                    return InternshipCard(
                      internship: i,
                      heroPrefix: 'admin',
                      showMyStatus: false,
                      onTap: () async {
                        await Navigator.push(context,
                            MaterialPageRoute(builder: (_) => InternshipDetailScreen(initial: i, heroTag: 'admin-${i.id}')));
                        refresh();
                      },
                      extraChips: [
                        if (st != 'open') StatusChip(st, small: true),
                        if (i.isFeatured) Pill('Featured', icon: Icons.star_rounded, color: cs.secondary),
                      ],
                      trailing: IconButton(
                        tooltip: i.isFeatured ? 'Remove from featured' : 'Mark as featured',
                        onPressed: () => _feature(i),
                        icon: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                          child: Icon(
                            i.isFeatured ? Icons.star_rounded : Icons.star_outline_rounded,
                            key: ValueKey(i.isFeatured),
                            color: i.isFeatured ? cs.secondary : cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ).staggered(k);
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
