import 'package:flutter/material.dart';

import '../../widgets/app_shell.dart';
import 'applicants_tab.dart';
import 'company_dashboard_tab.dart';
import 'interns_tab.dart';
import 'vacancies_tab.dart';

/// Company app. Nav per SPEC section 7: Dashboard · Vacancies · Applicants · Interns.
/// (Dashboard quick actions use these indexes: 0, 1, 2, 3.)
class CompanyShell extends StatelessWidget {
  const CompanyShell({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppShell(tabs: [
      ShellTab('Dashboard', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, CompanyDashboardTab(), nav: 'Home'),
      ShellTab('Vacancies', Icons.work_outline_rounded, Icons.work_rounded, VacanciesTab()),
      ShellTab('Applicants', Icons.people_outline_rounded, Icons.people_rounded, ApplicantsTab()),
      ShellTab('Interns', Icons.badge_outlined, Icons.badge_rounded, InternsTab()),
    ]);
  }
}
