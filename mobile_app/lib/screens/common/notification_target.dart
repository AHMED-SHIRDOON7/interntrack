import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../company/application_detail_screen.dart';
import '../company/vacancy_detail_screen.dart';
import '../coordinator/approvals_tab.dart';
import '../coordinator/internships_admin_screen.dart';
import '../placements/placement_detail_screen.dart';
import '../student/applications_tab.dart';
import '../student/my_internship_tab.dart';
import '../student/student_shell.dart';
import 'posts_screen.dart';

/// Where a notification leads (SPEC section 4 "Notifications"): built from `type` + `ref_id` + the reader's role.
///
/// | type        | ref_id          | student                         | company                    | coordinator                  |
/// |-------------|-----------------|---------------------------------|----------------------------|------------------------------|
/// | application | application id  | that application                | that application           | (internship id) Internships  |
/// |             | internship id*  |                                 | *"Internship featured" → vacancy |                        |
/// | placement   | placement id    | My Internship tab               | placement detail           | placement detail             |
/// | progress    | placement id    | placement + "Week N" report     | placement + "Week N" report| placement detail             |
/// | evaluation  | placement id    | placement (evaluation/certificate) | placement detail        | placement detail             |
/// | account     | account id      | Home tab                        | Home tab                   | Approvals (student/company)  |
/// | post        | post id         | that post                       | that post                  | that post                    |
///
/// [goTab] switches the bottom-navigation tab of the shell (the notifications screen is closed first).
Future<void> openNotificationTarget(BuildContext context, AppNotification n, {ValueChanged<int>? goTab}) async {
  final role = context.read<AuthProvider>().user?.role ?? 'student';
  final ref = n.refId;
  final week = int.tryParse(RegExp(r'Week (\d+)').firstMatch(n.message)?.group(1) ?? '');

  Future<void> push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  void tab(int i) {
    if (goTab == null) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    goTab(i);
  }

  switch (n.type) {
    case 'post':
      await push(ref != null ? PostDetailScreen(postId: ref) : const PostsScreen());
    case 'account':
      if (role == 'coordinator') {
        ApprovalsTab.focus.value = n.title.toLowerCase().contains('company') ? 'company' : 'student';
        tab(1);
      } else {
        tab(0);
      }
    case 'application':
      if (ref == null) return;
      if (role == 'student') {
        await push(StudentApplicationScreen(id: ref));
      } else if (role == 'coordinator') {
        await push(const InternshipsAdminScreen());
      } else if (n.title == 'Internship featured') {
        try {
          final i = await Repo.internship(ref);
          if (context.mounted) await push(VacancyDetailScreen(initial: i));
        } catch (e) {
          if (context.mounted) showMsg(context, '$e', error: true);
        }
      } else {
        await push(ApplicationDetailScreen(id: ref));
      }
    case 'placement' || 'progress' || 'evaluation':
      if (ref == null) return;
      if (role == 'student') {
        if (n.type == 'placement' && goTab != null) {
          tab(StudentTabs.myInternship);
        } else {
          await push(StudentPlacementScreen(id: ref, openWeek: n.type == 'progress' ? week : null));
        }
      } else {
        await push(PlacementDetailScreen(id: ref, openWeek: n.type == 'progress' ? week : null));
      }
  }
}
