import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'applicants_tab.dart';
import 'vacancy_actions.dart';
import 'vacancy_detail_screen.dart';
import 'vacancy_form_screen.dart';
import '../../services/data_sync.dart';

/// Company "Vacancies": filter + search, "+ Post vacancy" FAB, card ⋮ menu
/// (View, Applicants, Edit, Close / Reopen, Delete) → vacancy detail.
class VacanciesTab extends StatefulWidget {
  const VacanciesTab({super.key});

  @override
  State<VacanciesTab> createState() => _VacanciesTabState();
}

class _VacanciesTabState extends State<VacanciesTab> with AutoRefresh {
  static const _filters = ['all', 'open', 'closed', 'expired', 'featured'];
  String _filter = 'all';
  String _q = '';
  final _search = TextEditingController();
  late Future<List<Internship>> _future = Repo.companyInternships();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Future<void> reloadData() async {
    final f = Repo.companyInternships();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _create() async {
    final user = context.read<AuthProvider>().user;
    if (user != null && user.isPending) {
      showMsg(context, 'Your company is not approved yet. You can post vacancies after approval.', error: true);
      return;
    }
    if (await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const VacancyFormScreen())) == true) refresh();
  }

  Future<void> _open(Internship i) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VacancyDetailScreen(initial: i)));
    refresh();
  }

  Future<void> _onAction(Internship i, VacancyAction a) async {
    var changed = false;
    switch (a) {
      case VacancyAction.view:
        return _open(i);
      case VacancyAction.applicants:
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ApplicantsScreen(internship: i)));
        changed = true;
      case VacancyAction.edit:
        changed = await VacancyActions.edit(context, i);
      case VacancyAction.toggle:
        changed = await VacancyActions.toggle(context, i);
      case VacancyAction.delete:
        changed = await VacancyActions.delete(context, i);
    }
    if (changed && mounted) refresh();
  }

  bool _match(Internship i) {
    final st = VacancyActions.statusOf(i);
    final okFilter = switch (_filter) {
      'all' => true,
      'featured' => i.isFeatured,
      _ => st == _filter,
    };
    if (!okFilter) return false;
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    return [i.title, i.location, i.categoryName].any((v) => v.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'post-vacancy',
        onPressed: _create,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Post vacancy'),
      ),
      body: Column(
        children: [
          if (user != null && user.isPending)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: PendingBanner(role: user.role, note: user.approvalStatus == 'rejected' ? user.approvalNote : null),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SearchField(
              controller: _search,
              hint: 'Search your vacancies',
              onSearch: () => setState(() => _q = _search.text.trim()),
            ),
          ),
          FilterBar(
            values: _filters,
            selected: _filter,
            labelOf: (s) => s == 'all' ? 'All' : (s == 'featured' ? 'Featured' : statusLabel(s)),
            onSelected: (s) => setState(() => _filter = s),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: refresh,
              child: FutureView<List<Internship>>(
                future: _future,
                onRetry: refresh,
                builder: (all) {
                  final list = all.where(_match).toList();
                  if (list.isEmpty) {
                    return EmptyState(
                      icon: Icons.work_off_outlined,
                      title: all.isEmpty ? 'No vacancies yet' : 'Nothing found',
                      message: all.isEmpty
                          ? 'Post your first internship vacancy so students can apply.'
                          : 'No vacancies match this filter.',
                      action: all.isEmpty
                          ? FilledButton.icon(
                              onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('Post vacancy'))
                          : null,
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: list.length,
                    itemBuilder: (_, k) {
                      final i = list[k];
                      final st = VacancyActions.statusOf(i);
                      return InternshipCard(
                        internship: i,
                        heroPrefix: 'vacancies',
                        showMyStatus: false,
                        onTap: () => _open(i),
                        extraChips: [
                          if (st != 'open') StatusChip(st, small: true),
                          if (i.isFeatured) const Pill('Featured', icon: Icons.star_rounded),
                          Pill('${i.remainingSlots}/${i.slots} slots left', icon: Icons.event_seat_outlined),
                        ],
                        trailing: PopupMenuButton<VacancyAction>(
                          tooltip: 'Vacancy actions',
                          icon: const Icon(Icons.more_vert_rounded),
                          onSelected: (a) => _onAction(i, a),
                          itemBuilder: (ctx) => VacancyActions.menu(ctx, i),
                        ),
                      ).staggered(k);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
