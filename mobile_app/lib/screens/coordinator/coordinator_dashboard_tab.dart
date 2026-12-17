import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../common/posts_screen.dart';
import 'categories_screen.dart';
import 'companies_screen.dart';
import 'internships_admin_screen.dart';
import 'students_screen.dart';
import 'approvals_tab.dart';
import '../../services/data_sync.dart';

/// Coordinator dashboard: solid blue header, "Needs attention" (only counts > 0, amber),
/// 2-column grid of small stat cards, "Manage" list. Charts live on the Reports tab.
/// Tabs: 0 Dashboard · 1 Approvals · 2 Placements · 3 Reports.
class CoordinatorDashboardTab extends StatefulWidget {
  const CoordinatorDashboardTab({super.key});

  @override
  State<CoordinatorDashboardTab> createState() => _CoordinatorDashboardTabState();
}

class _CoordinatorDashboardTabState extends State<CoordinatorDashboardTab> with AutoRefresh {
  late Future<Map<String, dynamic>> _future = Repo.dashboard();

  @override
  Future<void> reloadData() async {
    final f = Repo.dashboard();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
    if (mounted) AppShell.of(context)?.refreshBadge();
  }

  void _go(int i) => AppShell.of(context)?.goTo(i);

  void _approvals(String type) {
    ApprovalsTab.focus.value = type;
    _go(1);
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return RefreshIndicator(
      onRefresh: refresh,
      child: FutureView<Map<String, dynamic>>(
        future: _future,
        onRetry: refresh,
        loading: const DashboardSkeleton(),
        builder: (d) {
          int n(String k) => (d[k] as num?)?.toInt() ?? 0;
          final children = <Widget>[
            HeaderCard(
              subtitle: greeting(),
              title: user?.name ?? 'Coordinator',
              lines: [
                AppConfig.agencyName,
                '${n('ongoing_placements')} ongoing · ${n('completed_placements')} completed',
              ],
            ),
            NeedsAttention([
              AttentionItem(n('pending_students'), 'Student accounts to verify', Icons.school_outlined,
                  onTap: () => _approvals('student')),
              AttentionItem(n('pending_companies'), 'Companies to approve', Icons.business_outlined,
                  onTap: () => _approvals('company')),
              AttentionItem(n('pending_placements'), 'Placements to approve', Icons.badge_outlined,
                  onTap: () => _approvals('placement')),
              AttentionItem(n('pending_reports'), 'Weekly reports waiting for review', Icons.description_outlined,
                  onTap: () => _go(2)),
              AttentionItem(n('inactive_placements'), 'Placements with no report for 7+ days',
                  Icons.notification_important_outlined, onTap: () => _go(2)),
              AttentionItem(n('certificates_ready'), 'Certificates ready to issue', Icons.workspace_premium_outlined,
                  onTap: () => _go(2)),
            ]),
            StatGrid([
              StatCard(
                  label: 'Students', value: n('students'), icon: Icons.school_rounded, onTap: () => _push(const StudentsScreen())),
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
                  label: 'Ongoing placements', value: n('ongoing_placements'), icon: Icons.play_circle_rounded, onTap: () => _go(2)),
              StatCard(label: 'Completed', value: n('completed_placements'), icon: Icons.task_alt_rounded, onTap: () => _go(2)),
              StatCard(label: 'Posts', value: n('posts'), icon: Icons.dynamic_feed_rounded, onTap: () => _push(const PostsScreen())),
            ]),
            const SectionHeader('Manage'),
            LinkList([
              (Icons.category_outlined, 'Categories', () => _push(const CategoriesScreen())),
              (Icons.work_outline_rounded, 'Internships', () => _push(const InternshipsAdminScreen())),
              (Icons.dynamic_feed_outlined, 'Posts', () => _push(const PostsScreen())),
              (Icons.insights_outlined, 'Reports', () => _go(3)),
            ]),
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
