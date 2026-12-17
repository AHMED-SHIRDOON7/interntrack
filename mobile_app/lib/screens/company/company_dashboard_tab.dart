import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/charts.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'vacancy_form_screen.dart';
import '../common/posts_screen.dart';
import '../../widgets/post_widgets.dart';
import '../../services/data_sync.dart';

class _DashData {
  final Map<String, dynamic> d;
  final Post? latestPost;
  _DashData(this.d, this.latestPost);
}

/// Company dashboard: solid blue header, "Needs attention" (amber counts > 0), small stat grid,
/// latest post, "Manage" list, applicants-per-vacancy chart.
/// Tabs of the company shell: 0 Dashboard · 1 Vacancies · 2 Applicants · 3 Interns.
class CompanyDashboardTab extends StatefulWidget {
  const CompanyDashboardTab({super.key});

  @override
  State<CompanyDashboardTab> createState() => _CompanyDashboardTabState();
}

class _CompanyDashboardTabState extends State<CompanyDashboardTab> with AutoRefresh {
  late Future<_DashData> _future = _load();

  Future<_DashData> _load() async {
    final r = await Future.wait([Repo.dashboard(), Repo.posts(perPage: 1)]);
    final posts = (r[1] as PostPage).items;
    return _DashData(r[0] as Map<String, dynamic>, posts.isEmpty ? null : posts.first);
  }

  @override
  Future<void> reloadData() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
    if (!mounted) return;
    AppShell.of(context)?.refreshBadge();
    context.read<AuthProvider>().refresh().catchError((_) {}); // account status / completion
  }

  void _go(int tab) => AppShell.of(context)?.goTo(tab);

  Future<void> _post() async {
    final user = context.read<AuthProvider>().user;
    if (user != null && user.isPending) {
      showMsg(context, 'Your company is not approved yet. You can post vacancies after approval.', error: true);
      return;
    }
    final created = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const VacancyFormScreen()));
    if (created == true) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: refresh,
      child: FutureView<_DashData>(
        future: _future,
        onRetry: refresh,
        loading: const DashboardSkeleton(),
        builder: (data) {
          final d = data.d;
          int n(String k) => (d[k] as num?)?.toInt() ?? 0;
          final perVacancy = [
            for (final m in (d['applicants_per_vacancy'] as List? ?? const []).cast<Map>())
              ChartItem('${m['title']}', (m['count'] as num?) ?? 0, cs.primary),
          ];
          final children = <Widget>[
            if (user != null && user.isPending)
              PendingBanner(role: user.role, note: user.approvalStatus == 'rejected' ? user.approvalNote : null),
            HeaderCard(
              subtitle: greeting(),
              title: user?.name ?? 'Company',
              lines: ['${n('open_vacancies')} open vacancies · ${n('interns')} active interns'],
            ),
            NeedsAttention([
              AttentionItem(n('new_applicants'), 'New applications to review', Icons.person_search_outlined, onTap: () => _go(2)),
              AttentionItem(n('interviews'), 'Interviews scheduled', Icons.event_available_outlined, onTap: () => _go(2)),
              AttentionItem(n('pending_reports'), 'Weekly reports to review', Icons.rate_review_outlined, onTap: () => _go(3)),
            ]),
            StatGrid([
              StatCard(label: 'Vacancies', value: n('vacancies'), icon: Icons.work_rounded, onTap: () => _go(1)),
              StatCard(label: 'Open vacancies', value: n('open_vacancies'), icon: Icons.lock_open_rounded, onTap: () => _go(1)),
              StatCard(label: 'Applicants', value: n('applicants'), icon: Icons.people_rounded, onTap: () => _go(2)),
              StatCard(label: 'Interviews', value: n('interviews'), icon: Icons.event_available_rounded, onTap: () => _go(2)),
              StatCard(label: 'Active interns', value: n('interns'), icon: Icons.badge_rounded, onTap: () => _go(3)),
              StatCard(
                  label: 'Awaiting approval', value: n('pending_placements'), icon: Icons.pending_actions_rounded, onTap: () => _go(3)),
            ]),
            if (data.latestPost != null)
              LatestPostBanner(
                data.latestPost!,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostsScreen())),
              ),
            const SectionHeader('Manage'),
            LinkList([
              (Icons.add_box_outlined, 'Post vacancy', _post),
              (Icons.people_alt_outlined, 'Review applicants', () => _go(2)),
              (Icons.fact_check_outlined, 'Weekly reports', () => _go(3)),
              (Icons.dynamic_feed_outlined, 'Posts', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostsScreen()))),
            ]),
            ChartCard(
              title: 'Applicants per vacancy',
              subtitle: 'Withdrawn applications are not counted · tap a bar for details',
              icon: Icons.bar_chart_rounded,
              child: perVacancy.isEmpty
                  ? EmptyState(
                      inline: true,
                      icon: Icons.work_off_outlined,
                      message: 'Post your first vacancy to see applicants here.',
                      action: FilledButton.icon(
                          onPressed: _post, icon: const Icon(Icons.add_rounded), label: const Text('Post vacancy')),
                    )
                  : SimpleBarChart(items: perVacancy),
            ),
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.m, AppSpace.s, AppSpace.m, AppSpace.l + 8),
            children: [for (var i = 0; i < children.length; i++) children[i].staggered(i)],
          );
        },
      ),
    );
  }
}
