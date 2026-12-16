import 'package:flutter/material.dart';

import '../../widgets/app_shell.dart';
import '../common/announcements_screen.dart';
import 'approvals_tab.dart';
import 'categories_screen.dart';
import 'companies_screen.dart';
import 'coordinator_dashboard_tab.dart';
import 'internships_admin_screen.dart';
import 'placements_tab.dart';
import 'reports_tab.dart';
import 'students_screen.dart';

/// Coordinator app. Nav per SPEC section 7: Dashboard · Approvals · Placements · Reports
/// (indexes 0–3, used by the dashboard alerts). Drawer: Students, Companies, Categories,
/// Internships (feature), Announcements (create / edit / pin / delete, optional image).
class CoordinatorShell extends StatelessWidget {
  const CoordinatorShell({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      tabs: const [
        ShellTab('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, CoordinatorDashboardTab(),
            nav: 'Home'),
        ShellTab('Approvals', Icons.fact_check_outlined, Icons.fact_check_rounded, ApprovalsTab()),
        ShellTab('Placements', Icons.work_history_outlined, Icons.work_history_rounded, PlacementsMonitorTab()),
        ShellTab('Reports', Icons.insights_outlined, Icons.insights_rounded, ReportsTab()),
      ],
      drawerLinks: [
        DrawerLink('Students', Icons.school_outlined, (_) => const StudentsScreen()),
        DrawerLink('Companies', Icons.business_outlined, (_) => const CompaniesScreen()),
        DrawerLink('Categories', Icons.category_outlined, (_) => const CategoriesScreen()),
        DrawerLink('Internships', Icons.star_outline_rounded, (_) => const InternshipsAdminScreen()),
        DrawerLink('Announcements', Icons.campaign_outlined, (_) => const AnnouncementsScreen()),
      ],
    );
  }
}
