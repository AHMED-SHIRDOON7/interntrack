import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import 'vacancy_form_screen.dart';
import '../common/posts_screen.dart';
import '../../widgets/post_widgets.dart';
import '../../services/data_sync.dart';

class _DashData {
  final Map<String, dynamic> d;
  final List<Internship> vacancies;
  final Post? latestPost;
  _DashData(this.d, this.vacancies, this.latestPost);
}

/// Company dashboard: hero, animated stat cards, applicants-per-vacancy chart, quick actions.
/// Tabs of the company shell: 0 Dashboard · 1 Vacancies · 2 Applicants · 3 Interns.
class CompanyDashboardTab extends StatefulWidget {
  const CompanyDashboardTab({super.key});

  @override
  State<CompanyDashboardTab> createState() => _CompanyDashboardTabState();
}

class _CompanyDashboardTabState extends State<CompanyDashboardTab> with AutoRefresh {
  late Future<_DashData> _future = _load();

  Future<_DashData> _load() async {
    final r = await Future.wait([Repo.dashboard(), Repo.companyInternships(), Repo.posts(perPage: 1)]);
    final posts = (r[2] as PostPage).items;
    return _DashData(r[0] as Map<String, dynamic>, r[1] as List<Internship>, posts.isEmpty ? null : posts.first);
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
          final colorById = {for (final v in data.vacancies) v.id: categoryColor(v.categoryColor)};
          final perVacancy = [
            for (final m in (d['applicants_per_vacancy'] as List? ?? const []).cast<Map>())
              ChartItem('${m['title']}', (m['count'] as num?) ?? 0, colorById[m['internship_id']] ?? cs.primary),
          ];
          final children = <Widget>[
            if (user != null && user.isPending)
              PendingBanner(role: user.role, note: user.approvalStatus == 'rejected' ? user.approvalNote : null),
            GradientHeroCard(
              subtitle: greeting(),
              title: user?.name ?? 'Company',
              lines: [
                '${n('open_vacancies')} open vacancies · ${n('applicants')} applicants',
                if (n('new_applicants') > 0) '${n('new_applicants')} new applications to review',
              ],
              trailing: const Icon(Icons.business_center_rounded, color: Colors.white, size: 46),
            ),
            StatGrid([
              StatCard(label: 'Vacancies', value: n('vacancies'), icon: Icons.work_rounded, onTap: () => _go(1)),
              StatCard(label: 'Open vacancies', value: n('open_vacancies'), icon: Icons.lock_open_rounded, onTap: () => _go(1)),
              StatCard(label: 'Applicants', value: n('applicants'), icon: Icons.people_rounded, onTap: () => _go(2)),
              StatCard(
                  label: 'New applicants',
                  value: n('new_applicants'),
                  icon: Icons.fiber_new_rounded,
                  color: n('new_applicants') > 0 ? cs.secondary : null,
                  onTap: () => _go(2)),
              StatCard(label: 'Interviews', value: n('interviews'), icon: Icons.event_available_rounded, onTap: () => _go(2)),
              StatCard(label: 'Active interns', value: n('interns'), icon: Icons.badge_rounded, onTap: () => _go(3)),
              StatCard(
                  label: 'Awaiting coordinator approval',
                  value: n('pending_placements'),
                  icon: Icons.pending_actions_rounded,
                  color: n('pending_placements') > 0 ? cs.secondary : null,
                  onTap: () => _go(3)),
              StatCard(
                  label: 'Reports to review',
                  value: n('pending_reports'),
                  icon: Icons.rate_review_rounded,
                  color: n('pending_reports') > 0 ? cs.secondary : null,
                  onTap: () => _go(3)),
            ]),
            if (data.latestPost != null)
              LatestPostBanner(
                data.latestPost!,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostsScreen())),
              ),
            const SectionHeader('Quick actions', icon: Icons.bolt_rounded),
            Row(children: [
              Expanded(child: _QuickAction(icon: Icons.add_box_rounded, label: 'Post vacancy', onTap: _post)),
              const SizedBox(width: 10),
              Expanded(child: _QuickAction(icon: Icons.people_alt_rounded, label: 'Review applicants', onTap: () => _go(2))),
              const SizedBox(width: 10),
              Expanded(child: _QuickAction(icon: Icons.fact_check_rounded, label: 'Weekly reports', onTap: () => _go(3))),
            ]),
            const SizedBox(height: 16),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [for (var i = 0; i < children.length; i++) children[i].staggered(i)],
          );
        },
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: cs.onPrimaryContainer),
              ),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}
