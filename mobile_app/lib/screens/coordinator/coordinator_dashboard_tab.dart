import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../common/announcements_screen.dart';
import 'categories_screen.dart';
import 'companies_screen.dart';
import 'internships_admin_screen.dart';
import 'students_screen.dart';
import 'summary_charts.dart';
import '../../services/data_sync.dart';

/// Coordinator dashboard: hero, alerts (pending approvals, inactive placements, certificates
/// ready), stat cards, charts (status donut, category bars, monthly trend), shortcuts.
/// Tabs: 0 Dashboard · 1 Approvals · 2 Placements · 3 Reports.
class CoordinatorDashboardTab extends StatefulWidget {
  const CoordinatorDashboardTab({super.key});

  @override
  State<CoordinatorDashboardTab> createState() => _CoordinatorDashboardTabState();
}

class _CoordinatorDashboardTabState extends State<CoordinatorDashboardTab> with AutoRefresh {
  late Future<(Map<String, dynamic>, Map<String, dynamic>)> _future = _load();

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final r = await Future.wait([Repo.dashboard(), Repo.reportsSummary()]);
    return (r[0], r[1]);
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
    if (mounted) AppShell.of(context)?.refreshBadge();
  }

  void _go(int i) => AppShell.of(context)?.goTo(i);

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: refresh,
      child: FutureView<(Map<String, dynamic>, Map<String, dynamic>)>(
        future: _future,
        onRetry: refresh,
        loading: const DashboardSkeleton(),
        builder: (data) {
          final d = data.$1;
          final charts = SummaryCharts(data.$2);
          int n(String k) => (d[k] as num?)?.toInt() ?? 0;
          final alerts = <Widget>[
            if (n('pending_approvals') > 0)
              NoticeCard(
                secondary: true,
                icon: Icons.fact_check_rounded,
                title: '${n('pending_approvals')} approval(s) waiting',
                message: '${n('pending_students')} student(s), ${n('pending_companies')} company(ies), '
                    '${n('pending_placements')} placement(s). Tap to review.',
                onTap: () => _go(1),
              ),
            if (n('inactive_placements') > 0)
              NoticeCard(
                secondary: true,
                icon: Icons.notification_important_rounded,
                title: '${n('inactive_placements')} inactive placement(s)',
                message: 'No weekly report for 7 days or more. Tap to follow up.',
                onTap: () => _go(2),
              ),
            if (n('certificates_ready') > 0)
              NoticeCard(
                icon: Icons.workspace_premium_rounded,
                title: '${n('certificates_ready')} certificate(s) ready to issue',
                message: 'Completed and evaluated placements. Tap to open placements.',
                onTap: () => _go(2),
              ),
          ];
          final children = <Widget>[
            GradientHeroCard(
              subtitle: greeting(),
              title: user?.name ?? 'Coordinator',
              lines: [
                AppConfig.agencyName,
                '${n('ongoing_placements')} ongoing · ${n('completed_placements')} completed placements',
              ],
              trailing: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: 46),
            ),
            if (alerts.isEmpty)
              const NoticeCard(
                  icon: Icons.check_circle_rounded, title: 'All caught up', message: 'No pending approvals or alerts.')
            else
              ...alerts,
            const SizedBox(height: 4),
            StatGrid([
              StatCard(
                  label: 'Students',
                  value: n('students'),
                  icon: Icons.school_rounded,
                  onTap: () => _push(const StudentsScreen())),
              StatCard(
                  label: 'Companies',
                  value: n('companies'),
                  icon: Icons.business_rounded,
                  onTap: () => _push(const CompaniesScreen())),
              StatCard(
                  label: 'Open internships',
                  value: n('open_internships'),
                  icon: Icons.work_rounded,
                  onTap: () => _push(const InternshipsAdminScreen())),
              StatCard(
                  label: 'Pending approvals',
                  value: n('pending_approvals'),
                  icon: Icons.pending_actions_rounded,
                  color: n('pending_approvals') > 0 ? cs.secondary : null,
                  onTap: () => _go(1)),
              StatCard(
                  label: 'Ongoing placements',
                  value: n('ongoing_placements'),
                  icon: Icons.play_circle_rounded,
                  onTap: () => _go(2)),
              StatCard(label: 'Completed', value: n('completed_placements'), icon: Icons.task_alt_rounded, onTap: () => _go(2)),
              StatCard(
                  label: 'Inactive placements',
                  value: n('inactive_placements'),
                  icon: Icons.notification_important_rounded,
                  color: n('inactive_placements') > 0 ? cs.secondary : null,
                  onTap: () => _go(2)),
              StatCard(
                  label: 'Certificates issued',
                  value: n('certificates_issued'),
                  icon: Icons.workspace_premium_rounded,
                  onTap: () => _go(2)),
            ]),
            ChartCard(
              title: 'Placements by status',
              icon: Icons.donut_large_rounded,
              child: DonutChart(items: charts.byStatus(context), centerLabel: 'placements'),
            ),
            ChartCard(
              title: 'Placements by category',
              subtitle: 'Rejected placements are not counted',
              icon: Icons.bar_chart_rounded,
              child: SimpleBarChart(items: charts.byCategory()),
            ),
            ChartCard(
              title: 'Monthly trend',
              subtitle: 'Applications and placements, last 6 months',
              icon: Icons.show_chart_rounded,
              child: charts.trend(context),
            ),
            const SectionHeader('Manage', icon: Icons.tune_rounded),
            Card(
              child: Column(children: [
                _link(Icons.school_outlined, 'Students', 'Verify, view and block students', () => _push(const StudentsScreen())),
                const Divider(indent: 16, endIndent: 16, height: 1),
                _link(Icons.business_outlined, 'Companies', 'Approve, view and block companies',
                    () => _push(const CompaniesScreen())),
                const Divider(indent: 16, endIndent: 16, height: 1),
                _link(Icons.category_outlined, 'Categories', 'Add, edit and deactivate categories',
                    () => _push(const CategoriesScreen())),
                const Divider(indent: 16, endIndent: 16, height: 1),
                _link(Icons.star_outline_rounded, 'Internships', 'Feature or unfeature vacancies',
                    () => _push(const InternshipsAdminScreen())),
                const Divider(indent: 16, endIndent: 16, height: 1),
                _link(Icons.campaign_outlined, 'Announcements', 'Post, edit, pin and delete announcements',
                    () => _push(const AnnouncementsScreen())),
              ]),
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

  Widget _link(IconData icon, String title, String subtitle, VoidCallback onTap) => ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      );
}
