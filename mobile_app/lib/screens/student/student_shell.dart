import 'package:flutter/material.dart';

import '../../widgets/app_shell.dart';
import 'applications_tab.dart';
import 'cv_screen.dart';
import 'explore_tab.dart';
import 'home_tab.dart';
import 'my_internship_tab.dart';
import 'saved_screen.dart';

/// Tab indexes (used by AppShell.of(context)?.goTo(...)).
class StudentTabs {
  StudentTabs._();
  static const home = 0;
  static const explore = 1;
  static const applications = 2;
  static const myInternship = 3;
}

/// Student app — nav per SPEC section 7: Home · Explore · Applications · My Internship.
class StudentShell extends StatelessWidget {
  const StudentShell({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(
      tabs: const [
        ShellTab('Home', Icons.home_outlined, Icons.home_rounded, StudentHomeTab()),
        ShellTab('Explore', Icons.explore_outlined, Icons.explore_rounded, ExploreTab()),
        ShellTab('Applications', Icons.assignment_outlined, Icons.assignment_rounded, ApplicationsTab()),
        ShellTab('My Internship', Icons.work_outline_rounded, Icons.work_rounded, MyInternshipTab()),
      ],
      drawerLinks: [
        DrawerLink('Saved', Icons.bookmark_outline_rounded, (ctx) {
          final shell = AppShell.of(ctx); // captured now: the drawer is closed later
          return SavedScreen(onExplore: () => shell?.goTo(StudentTabs.explore));
        }),
        DrawerLink('My CV', Icons.description_outlined, (_) => const CvScreen()),
      ],
    );
  }
}
