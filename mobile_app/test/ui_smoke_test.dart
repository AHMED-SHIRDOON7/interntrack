import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:internship_tracker/models/models.dart';
import 'package:internship_tracker/providers/auth_provider.dart';
import 'package:internship_tracker/providers/theme_provider.dart';
import 'package:internship_tracker/screens/auth/forgot_password_screen.dart';
import 'package:internship_tracker/screens/auth/login_screen.dart';
import 'package:internship_tracker/screens/auth/register_company_screen.dart';
import 'package:internship_tracker/screens/auth/register_student_screen.dart';
import 'package:internship_tracker/screens/common/edit_profile_screen.dart';
import 'package:internship_tracker/screens/common/notifications_screen.dart';
import 'package:internship_tracker/screens/common/profile_screen.dart';
import 'package:internship_tracker/screens/student/applications_tab.dart';
import 'package:internship_tracker/screens/student/cv_screen.dart';
import 'package:internship_tracker/screens/student/internship_detail_screen.dart';
import 'package:internship_tracker/screens/student/student_shell.dart';
import 'package:internship_tracker/screens/common/about_screen.dart';
import 'package:internship_tracker/screens/common/posts_screen.dart';
import 'package:internship_tracker/screens/profiles/coordinator_profile_screen.dart';
import 'package:internship_tracker/screens/common/settings_screen.dart';
import 'package:internship_tracker/screens/company/company_shell.dart';
import 'package:internship_tracker/screens/company/applicants_tab.dart';
import 'package:internship_tracker/screens/company/application_detail_screen.dart';
import 'package:internship_tracker/screens/company/vacancy_detail_screen.dart';
import 'package:internship_tracker/screens/company/vacancy_form_screen.dart';
import 'package:internship_tracker/screens/coordinator/categories_screen.dart';
import 'package:internship_tracker/screens/coordinator/companies_screen.dart';
import 'package:internship_tracker/screens/coordinator/internships_admin_screen.dart';
import 'package:internship_tracker/screens/coordinator/students_screen.dart';
import 'package:internship_tracker/screens/profiles/company_profile_screen.dart';
import 'package:internship_tracker/screens/profiles/student_profile_screen.dart';
import 'package:internship_tracker/screens/coordinator/coordinator_shell.dart';
import 'package:internship_tracker/screens/coordinator/approvals_tab.dart';
import 'package:internship_tracker/screens/placements/placement_detail_screen.dart';
import 'package:internship_tracker/screens/student/category_screen.dart';
import 'package:internship_tracker/screens/student/my_internship_tab.dart';
import 'package:internship_tracker/screens/student/report_form_screen.dart';
import 'package:internship_tracker/screens/student/saved_screen.dart';
import 'package:internship_tracker/services/mock_backend.dart';
import 'package:internship_tracker/services/repository.dart';
import 'package:internship_tracker/services/server_config.dart';
import 'package:internship_tracker/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the main student screens on a small phone (360 × 690) with large text
/// in light and dark mode. Any RenderFlex overflow / exception fails the test.
void main() {
  AppTheme.useGoogleFonts = false;

  Future<void> wait(WidgetTester t, [int ms = 1200]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<AuthProvider> loggedIn(WidgetTester t, String email, {String role = Roles.student, String password = 'password123'}) async {
    SharedPreferences.setMockInitialValues({'use_mock_data': true});
    await ServerConfig.load(); // tests run on the in-memory mock
    MockBackend.reset();
    final auth = AuthProvider();
    await t.runAsync(() async {
      await auth.init();
      await auth.login(email, password, role);
    });
    return auth;
  }

  Future<void> pumpApp(WidgetTester t, AuthProvider auth, Widget home, {double scale = 1.3, bool dark = false}) async {
    t.view.physicalSize = const Size(360, 690);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(create: (_) => ThemeProvider(dark ? ThemeMode.dark : ThemeMode.light)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    ));
    await wait(t);
  }

  Future<void> unmount(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await wait(t, 600);
  }

  for (final dark in [false, true]) {
    testWidgets('student tabs render without overflow (dark: $dark)', (t) async {
      final auth = await loggedIn(t, 'student@internship.so');
      await pumpApp(t, auth, const StudentShell(), dark: dark);
      expect(find.byType(StudentShell), findsOneWidget);
      for (final tab in ['Explore', 'Applications', 'My Internship', 'Home']) {
        await t.tap(find.text(tab).last);
        await wait(t);
      }
      // drawer
      await t.tap(find.byTooltip('Open navigation menu'));
      await wait(t, 800);
      expect(find.text('Logout'), findsWidgets);
      await unmount(t);
    });
  }

  testWidgets('my internship + applications (interview) + detail + profile', (t) async {
    final auth = await loggedIn(t, 'student2@internship.so');
    await pumpApp(t, auth, const StudentShell());
    await t.tap(find.text('Applications').last);
    await wait(t);
    final interviewTab = find.descendant(of: find.byType(TabBar), matching: find.text('Interview'));
    await t.ensureVisible(interviewTab);
    await wait(t);
    await t.tap(interviewTab);
    await wait(t);
    expect(find.byType(InterviewCard, skipOffstage: false), findsOneWidget);
    await unmount(t);

    final hodan = await loggedIn(t, 'student@internship.so');
    await pumpApp(t, hodan, const StudentShell());
    await t.tap(find.text('My Internship').last);
    await wait(t, 1500);
    expect(find.text('Weekly reports'), findsOneWidget);
    await unmount(t);

    await pumpApp(
      t,
      hodan,
      InternshipDetailScreen(
        initial: Internship(id: 1, companyId: 1, categoryId: 1, title: 'Mobile App Developer Intern'),
        heroTag: 'x',
      ),
    );
    expect(find.textContaining('Placement'), findsNothing);
    await unmount(t);

    for (final page in const [ProfileScreen(), EditProfileScreen(), CvScreen(), NotificationsScreen()]) {
      await pumpApp(t, hodan, page);
      await unmount(t);
    }
  });

  // BUG 4: the bar of an internship the student already applied for stretched over the whole page.
  for (final dark in [false, true]) {
    testWidgets('applied internship: normal bar, status chip, View application (dark: $dark)', (t) async {
      final auth = await loggedIn(t, 'student2@internship.so');
      final apps = (await t.runAsync(Repo.myApplications))!;
      final a = apps.firstWhere((x) => x.status == 'interview');
      await pumpApp(
        t,
        auth,
        InternshipDetailScreen(
          initial: Internship(id: a.internshipId, companyId: 0, categoryId: 0, title: a.internshipTitle),
          heroTag: 'x',
        ),
        dark: dark,
      );
      await wait(t, 1500);
      final view = find.text('View application');
      expect(view, findsOneWidget);
      expect(find.textContaining('Applied ·'), findsNothing);
      // bar keeps its natural height and the internship info stays visible above it
      final bar = t.getRect(find.ancestor(of: view, matching: find.byType(SafeArea)).first);
      expect(bar.height, lessThan(160));
      expect(find.text(a.internshipTitle), findsWidgets);
      await t.scrollUntilVisible(find.text('Deadline'), 150, scrollable: find.byType(Scrollable).first);
      expect(find.text('Deadline'), findsOneWidget);
      expect(find.text(a.companyName), findsWidgets);
      await t.tap(view);
      await wait(t, 1500);
      expect(find.byType(StudentApplicationScreen), findsOneWidget);
      expect(find.byType(InterviewCard), findsOneWidget);
      await unmount(t);
    });
  }

  testWidgets('login + register steppers render on small phone', (t) async {
    SharedPreferences.setMockInitialValues({'use_mock_data': true});
    await ServerConfig.load(); // tests run on the in-memory mock
    final auth = AuthProvider();
    await t.runAsync(auth.init);
    for (final page in const [LoginScreen(), RegisterStudentScreen(), RegisterCompanyScreen()]) {
      await pumpApp(t, auth, page);
      await unmount(t);
    }
    // validation on empty step 1
    await pumpApp(t, auth, const RegisterStudentScreen());
    await t.tap(find.text('Next'));
    await wait(t, 400);
    expect(find.text('Select your gender'), findsOneWidget);
    await unmount(t);
  });

  Future<void> scrollAll(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      final s = find.byType(Scrollable);
      if (s.evaluate().isEmpty) return;
      await t.drag(s.first, const Offset(0, -500), warnIfMissed: false);
      await wait(t, 400);
    }
  }

  testWidgets('scroll through student pages (home, my internship, pending home)', (t) async {
    final hodan = await loggedIn(t, 'student@internship.so');
    await pumpApp(t, hodan, const StudentShell());
    await scrollAll(t);
    await t.tap(find.text('My Internship').last);
    await wait(t, 1500);
    await scrollAll(t);
    await unmount(t);

    // previous (completed) placement with evaluation + certificate
    await pumpApp(t, hodan, const StudentPlacementScreen(id: 3));
    await scrollAll(t);
    expect(find.textContaining(RegExp(r'^ITP-\d{4}-0001$'), skipOffstage: false), findsOneWidget);
    await unmount(t);

    // (logging in again resets the mock, so the pending account goes last)
    final pending = await loggedIn(t, 'pending.student@internship.so');
    await pumpApp(t, pending, const StudentShell());
    expect(find.text('Your account is awaiting verification'), findsOneWidget);
    await scrollAll(t);
    await unmount(t);
  });

  testWidgets('detail → apply sheet, report form, category, saved, settings, about, other shells', (t) async {
    final s2 = await loggedIn(t, 'student2@internship.so');
    await pumpApp(t, s2, InternshipDetailScreen(initial: Internship(id: 9, companyId: 4, categoryId: 5, title: 'x'), heroTag: 'h'));
    await scrollAll(t);
    await t.tap(find.text('Apply now'));
    await wait(t, 800);
    expect(find.text('Submit application'), findsOneWidget);
    await t.ensureVisible(find.text('Submit application'));
    await wait(t, 300);
    await t.tap(find.text('Submit application'));
    await wait(t, 400);
    expect(find.textContaining('Cover letter is required', skipOffstage: false), findsOneWidget);
    await unmount(t);

    final hodan = await loggedIn(t, 'student@internship.so');
    late Placement p;
    await t.runAsync(() async => p = await Repo.placement(1));
    await pumpApp(t, hodan, ReportFormScreen(placement: p));
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, hodan, ReportFormScreen(placement: p, report: p.reports.firstWhere((r) => r.status == 'needs_revision')));
    await unmount(t);

    for (final page in [
      CategoryScreen(category: Category(id: 1, name: 'Information Technology', icon: 'computer', color: '#6366F1', openInternships: 3)),
      const SavedScreen(),
      const SettingsScreen(),
      const AboutScreen(),
      const PostsScreen(),
      const CoordinatorProfileScreen(coordinatorId: 1),
      const PostDetailScreen(postId: 1),
      const CompanyShell(),
      const CoordinatorShell(),
    ]) {
      await pumpApp(t, hodan, page);
      await scrollAll(t);
      await unmount(t);
    }
  });

  testWidgets('register steppers: all steps render', (t) async {
    SharedPreferences.setMockInitialValues({'use_mock_data': true});
    await ServerConfig.load(); // tests run on the in-memory mock
    final auth = AuthProvider();
    await t.runAsync(auth.init);
    await pumpApp(t, auth, const RegisterCompanyScreen());
    await t.enterText(find.byType(TextFormField).at(0), 'Test Company');
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await wait(t, 500);
    await t.tap(find.text('Telecom').last);
    await wait(t, 500);
    await t.tap(find.text('Next'));
    await wait(t, 600);
    expect(find.text('Contact person *'), findsOneWidget);
    await unmount(t);
  });

  testWidgets('coordinator: approvals, placements monitor, placement detail, posts', (t) async {
    for (final dark in [false, true]) {
      final co = await loggedIn(t, 'coordinator@agency.so', role: Roles.coordinator, password: 'admin123');
      await pumpApp(t, co, const CoordinatorShell(), dark: dark);
      await t.tap(find.text('Approvals').last);
      await wait(t, 1500);
      expect(find.text('Students'), findsWidgets);
      await scrollAll(t);
      await t.ensureVisible(find.text('Placements').first);
      await wait(t, 400);
      await t.tap(find.text('Placements').first);
      await wait(t, 1000);
      await scrollAll(t);
      await unmount(t);

      await pumpApp(t, co, const CoordinatorShell(), dark: dark);
      await t.tap(find.text('Placements').last);
      await wait(t, 1500);
      await scrollAll(t);
      await unmount(t);

      for (final id in [1, 3, 4, 5]) {
        await pumpApp(t, co, PlacementDetailScreen(id: id), dark: dark);
        await scrollAll(t);
        await unmount(t);
      }
      await pumpApp(t, co, const PostsScreen(), dark: dark);
      await scrollAll(t);
      await unmount(t);
      await pumpApp(t, co, const CoordinatorProfileScreen(coordinatorId: 1), dark: dark);
      await scrollAll(t);
      await unmount(t);
      await pumpApp(t, co, const PostFormScreen(), dark: dark);
      await scrollAll(t);
      await unmount(t);
    }
  });

  testWidgets('company: interns tab, placement detail, profile approval card', (t) async {
    final co = await loggedIn(t, 'company@internship.so', role: Roles.company);
    await pumpApp(t, co, const CompanyShell());
    await t.tap(find.text('Interns').last);
    await wait(t, 1500);
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, co, const PlacementDetailScreen(id: 1));
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, co, const ProfileScreen());
    await wait(t, 800);
    expect(find.text('Approval status', skipOffstage: false), findsOneWidget);
    await scrollAll(t);
    await unmount(t);
  });

  testWidgets('company module: dashboard, vacancies, applicants, forms, detail screens', (t) async {
    final co = await loggedIn(t, 'company@internship.so', role: Roles.company);
    for (final dark in [false, true]) {
      await pumpApp(t, co, const CompanyShell(), dark: dark);
      await wait(t, 1500);
      await scrollAll(t);
      for (final tab in ['Vacancies', 'Applicants']) {
        await t.tap(find.text(tab).last);
        await wait(t, 1500);
        await scrollAll(t);
      }
      await unmount(t);
    }
    late List<Internship> vacancies;
    late List<Application> apps;
    await t.runAsync(() async {
      vacancies = await Repo.companyInternships();
      apps = await Repo.companyApplications();
    });
    await pumpApp(t, co, const VacancyFormScreen());
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, co, VacancyFormScreen(initial: vacancies.first));
    await wait(t, 1000);
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, co, VacancyDetailScreen(initial: vacancies.first));
    await wait(t, 1500);
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, co, ApplicantsScreen(internship: vacancies.first));
    await wait(t, 1500);
    await unmount(t);
    for (final a in apps.take(3)) {
      await pumpApp(t, co, ApplicationDetailScreen(id: a.id));
      await wait(t, 1500);
      await scrollAll(t);
      await unmount(t);
    }
    await pumpApp(t, co, StudentProfileScreen(studentId: apps.first.studentId));
    await wait(t, 1500);
    await scrollAll(t);
    await unmount(t);
  });

  testWidgets('coordinator module: dashboard, reports, students, companies, categories, internships', (t) async {
    final c = await loggedIn(t, 'coordinator@agency.so', role: Roles.coordinator, password: 'admin123');
    for (final dark in [false, true]) {
      await pumpApp(t, c, const CoordinatorShell(), dark: dark);
      await wait(t, 1500);
      await scrollAll(t);
      await t.tap(find.text('Reports').last);
      await wait(t, 1500);
      await scrollAll(t);
      await unmount(t);
    }
    for (final page in const [StudentsScreen(), CompaniesScreen(), CategoriesScreen(), InternshipsAdminScreen()]) {
      await pumpApp(t, c, page);
      await wait(t, 1500);
      await scrollAll(t);
      await unmount(t);
    }
    await pumpApp(t, c, const CompanyProfileScreen(companyId: 1));
    await wait(t, 1500);
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, c, const StudentProfileScreen(studentId: 1));
    await wait(t, 1500);
    await scrollAll(t);
    await unmount(t);
    await pumpApp(t, c, const PostFormScreen());
    await scrollAll(t);
    await unmount(t);
  });

  testWidgets('posts: like, reaction picker, comments sheet, follow from card (360 px, light + dark)', (t) async {
    for (final dark in [false, true]) {
      final c = await loggedIn(t, 'company@internship.so', role: Roles.company);
      await pumpApp(t, c, const PostsScreen(), dark: dark);
      await wait(t, 1500);
      expect(find.text('Posts'), findsWidgets);
      expect(find.text('Follow'), findsWidgets); // Geeska follows only coordinator 2; post 1 is by coordinator 1

      // tap Like (toggles the seeded "like" off), then long-press → picker → Love
      await t.ensureVisible(find.text('Like').first);
      await wait(t, 300);
      await t.tap(find.text('Like').first);
      await wait(t, 800);
      await t.ensureVisible(find.text('Like').first);
      await wait(t, 300);
      await t.longPress(find.text('Like').first);
      await wait(t, 400);
      expect(find.byKey(const ValueKey('react-love')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('react-love')));
      await wait(t, 800);
      expect(find.text('Love'), findsWidgets);

      // comments sheet: add a comment
      await t.ensureVisible(find.text('Comment').first);
      await wait(t, 300);
      await t.tap(find.text('Comment').first);
      await wait(t, 1200);
      expect(find.byKey(const ValueKey('comment-input')), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('comment-input')), 'Thanks for the update!');
      await t.tap(find.byKey(const ValueKey('comment-send')));
      await wait(t, 1200);
      expect(find.text('Thanks for the update!'), findsOneWidget);
      expect(find.text('Edit'), findsWidgets);
      await t.tap(find.byTooltip('Close'));
      await wait(t, 800);

      // follow from the card
      await t.ensureVisible(find.text('Follow').first);
      await wait(t, 300);
      await t.tap(find.text('Follow').first);
      await wait(t, 1500);
      await unmount(t);
    }
  });

  // ---------------------------------------------------------------
  //  Design system: dashboards (Part 2) — 360 px, text ×1.3, light + dark
  // ---------------------------------------------------------------
  /// No decoration on screen uses a gradient (one calm colour system).
  void expectNoGradients(WidgetTester t) {
    for (final w in t.widgetList(find.byWidgetPredicate((w) => w is Container || w is DecoratedBox || w is Ink))) {
      final d = switch (w) {
        Container c => c.decoration,
        DecoratedBox b => b.decoration,
        Ink i => i.decoration,
        _ => null,
      };
      expect(d is BoxDecoration ? d.gradient : null, isNull, reason: 'gradient found on ${w.runtimeType}');
    }
  }

  testWidgets('dashboards: blue header, needs attention, stat grid, manage list (light + dark)', (t) async {
    for (final dark in [false, true]) {
      // coordinator
      final k = await loggedIn(t, 'coordinator@agency.so', role: Roles.coordinator, password: 'admin123');
      await pumpApp(t, k, const CoordinatorShell(), dark: dark);
      await wait(t, 1500);
      expect(find.text('Placement Agency'), findsWidgets);
      expect(find.text('Needs attention'), findsOneWidget);
      for (final label in ['Student accounts to verify', 'Companies to approve', 'Placements to approve', 'Weekly reports waiting for review']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('All caught up'), findsNothing);
      expectNoGradients(t);
      for (final label in ['Students', 'Companies', 'Open internships', 'Ongoing placements', 'Completed', 'Posts', 'Manage']) {
        for (var i = 0; i < 15 && find.text(label).evaluate().isEmpty; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -150), warnIfMissed: false);
          await wait(t, 200);
        }
        expect(find.text(label), findsWidgets, reason: label);
      }
      for (final label in ['Categories', 'Internships', 'Reports']) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      // "Needs attention" → the right list (Approvals tab, Companies, pending)
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await wait(t, 400);
      await t.tap(find.text('Companies to approve'));
      await wait(t, 1500);
      expect(find.text('Nabad Media House'), findsWidgets);
      await t.tap(find.text('Home').last);
      await wait(t, 1000);
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await wait(t, 400);
      await t.tap(find.text('Student accounts to verify'));
      await wait(t, 1500);
      expect(find.text('Najma Hassan Ali'), findsWidgets);
      await unmount(t);

      // company
      final c = await loggedIn(t, 'company@internship.so', role: Roles.company);
      await pumpApp(t, c, const CompanyShell(), dark: dark);
      await wait(t, 1500);
      expect(find.text('Needs attention'), findsOneWidget);
      expect(find.text('New applications to review'), findsOneWidget);
      expectNoGradients(t);
      for (var i = 0; i < 15 && find.text('Manage').evaluate().isEmpty; i++) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -150), warnIfMissed: false);
        await wait(t, 200);
      }
      expect(find.text('Manage'), findsOneWidget);
      expect(find.text('Post vacancy'), findsWidgets);
      await scrollAll(t);
      await unmount(t);

      // student
      final s = await loggedIn(t, 'student2@internship.so');
      await pumpApp(t, s, const StudentShell(), dark: dark);
      await wait(t, 1500);
      expect(find.text('Interviews scheduled'), findsOneWidget);
      expect(find.text('Open applications'), findsOneWidget);
      expectNoGradients(t);
      await scrollAll(t);
      await unmount(t);
    }
  });

  // ---------------------------------------------------------------
  //  Bug fix: tapping a notification marks it read AND opens what it is about
  // ---------------------------------------------------------------
  testWidgets('notifications open what they are about (every type)', (t) async {
    bool isRead(String title) => MockBackend.instance.notifications.firstWhere((n) => n['title'] == title)['is_read'] == 1;
    Future<void> tapNotification(String title) async {
      for (var i = 0; i < 20 && find.text(title).evaluate().isEmpty; i++) {
        await t.drag(find.byType(Scrollable).last, const Offset(0, -200), warnIfMissed: false);
        await wait(t, 200);
      }
      final f = find.text(title).first;
      await t.ensureVisible(f);
      await wait(t, 300);
      await t.tap(f);
      await wait(t, 1800);
    }

    Future<void> back() async {
      final sheet = find.byType(BottomSheet);
      if (sheet.evaluate().isNotEmpty) {
        Navigator.of(t.element(sheet.first)).pop();
        await wait(t, 600);
      }
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await wait(t, 1000);
    }

    // student (Hodan): progress → placement + that week's report; post → the post; placement → My Internship
    final hodan = await loggedIn(t, 'student@internship.so');
    await pumpApp(t, hodan, const NotificationsScreen());
    await tapNotification('Report needs revision');
    expect(isRead('Report needs revision'), isTrue);
    expect(find.byType(StudentPlacementScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget); // Week 4 report opened
    expect(find.textContaining('Week 4'), findsWidgets);
    await back();
    await tapNotification('New post from Ilhan Abdullahi Nur');
    expect(find.byType(PostDetailScreen), findsOneWidget);
    await back();
    await unmount(t);
    await pumpApp(t, hodan, const StudentShell());
    await t.tap(find.byTooltip('Notifications'));
    await wait(t, 1500);
    await tapNotification('Placement approved!');
    expect(find.byType(NotificationsScreen), findsNothing); // closed → My Internship tab
    expect(find.text('Software Developer Intern'), findsWidgets);
    await unmount(t);

    // student 2: application → that application
    final s2 = await loggedIn(t, 'student2@internship.so');
    await pumpApp(t, s2, const NotificationsScreen());
    await tapNotification('Interview scheduled');
    expect(find.byType(StudentApplicationScreen), findsOneWidget);
    expect(find.text('Microfinance Officer Intern'), findsWidgets);
    await unmount(t);

    // pending student: account → Home
    final pending = await loggedIn(t, 'pending.student@internship.so');
    await pumpApp(t, pending, const StudentShell());
    await t.tap(find.text('Explore').last);
    await wait(t);
    await t.tap(find.byTooltip('Notifications'));
    await wait(t, 1500);
    await tapNotification('Welcome, Najma!');
    expect(find.byType(NotificationsScreen), findsNothing);
    expect(find.text('Najma Hassan Ali'), findsWidgets); // Home header
    await unmount(t);

    // company: application → application detail; progress → placement + Week 5 report
    final co = await loggedIn(t, 'company@internship.so', role: Roles.company);
    await pumpApp(t, co, const NotificationsScreen());
    await tapNotification('New application');
    expect(find.byType(ApplicationDetailScreen), findsOneWidget);
    await back();
    await tapNotification('New progress report');
    expect(find.byType(PlacementDetailScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.textContaining('Week 5'), findsWidgets);
    await unmount(t);

    // coordinator: placement → placement detail; account → Approvals (Companies)
    final k = await loggedIn(t, 'coordinator@agency.so', role: Roles.coordinator, password: 'admin123');
    await pumpApp(t, k, const NotificationsScreen());
    await tapNotification('Placement pending approval');
    expect(find.byType(PlacementDetailScreen), findsOneWidget);
    await unmount(t);
    await pumpApp(t, k, const CoordinatorShell());
    await t.tap(find.byTooltip('Notifications'));
    await wait(t, 1500);
    await tapNotification('New company');
    expect(find.byType(NotificationsScreen), findsNothing);
    expect(find.byType(ApprovalsTab), findsOneWidget);
    expect(find.text('Nabad Media House'), findsWidgets);
    await unmount(t);
  });

  for (final dark in [false, true]) {
    testWidgets('forgot password: email → 6 code boxes (paste, wrong code, resend) → new password → Login (dark: $dark)', (t) async {
      SharedPreferences.setMockInitialValues({'use_mock_data': true});
      await ServerConfig.load();
      MockBackend.reset();
      final auth = AuthProvider();
      await t.runAsync(auth.init);
      await pumpApp(t, auth, const LoginScreen(), dark: dark);

      // the Company test-account chip selects the Company role and fills the email
      final chip = find.widgetWithText(ActionChip, 'Company');
      await t.ensureVisible(chip);
      await t.tap(chip);
      await wait(t, 300);
      final link = find.byKey(const ValueKey('forgot-password'));
      await t.ensureVisible(link);
      await t.tap(link);
      await wait(t, 600);
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('company@internship.so'), findsOneWidget); // email carried over
      await t.ensureVisible(find.text('Send code'));
      await t.tap(find.text('Send code'));
      await wait(t, 1500);

      // step 2: six boxes, countdown, resend locked for 60 s
      expect(find.byType(ResetCodeScreen), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(find.byKey(ValueKey('code-box-$i')), findsOneWidget);
      }
      expect(find.textContaining('Code expires in 0'), findsOneWidget);
      expect(find.textContaining('Resend code in'), findsOneWidget);
      final code1 = MockBackend.instance.lastResetCode!;
      expect(find.textContaining('Your code is $code1'), findsOneWidget); // Demo-mode hint

      // a wrong code pasted into the first box → error, boxes cleared
      final wrong = ((int.parse(code1) + 1) % 1000000).toString().padLeft(6, '0');
      await t.enterText(find.byKey(const ValueKey('code-box-0')), wrong);
      await wait(t, 1200);
      expect(find.byKey(const ValueKey('reset-code-error')), findsOneWidget);
      expect(find.textContaining('4 tries left'), findsOneWidget);

      // typing one digit moves to the next box
      await t.enterText(find.byKey(const ValueKey('code-box-0')), '7');
      await t.pump();
      expect(t.widget<TextField>(find.byKey(const ValueKey('code-box-1'))).focusNode!.hasFocus, true);

      // after 60 s "Resend code" is enabled and sends a new code
      await wait(t, 61000);
      expect(find.text('Resend code'), findsOneWidget);
      await t.ensureVisible(find.text('Resend code'));
      await t.tap(find.text('Resend code'));
      await wait(t, 1200);
      // the mock's 60 s limit uses the real clock (the test clock is fake): the first code may still be the valid one
      final code2 = MockBackend.instance.lastResetCode ?? code1;
      expect(find.textContaining('Resend code in'), findsOneWidget);

      // the right code pasted → step 3
      await t.enterText(find.byKey(const ValueKey('code-box-0')), code2);
      await wait(t, 1500);
      expect(find.byType(NewPasswordScreen), findsOneWidget);
      await wait(t, 5000); // let the "code sent" snackbar go: it covers the button at 360 px
      await t.enterText(find.byType(TextFormField).at(0), 'newpass123');
      await t.enterText(find.byType(TextFormField).at(1), 'newpass12');
      await t.ensureVisible(find.text('Reset password'));
      await t.tap(find.text('Reset password'));
      await wait(t, 400);
      expect(find.text('Passwords do not match'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).at(1), 'newpass123');
      await t.ensureVisible(find.text('Reset password'));
      await t.tap(find.text('Reset password'));
      await wait(t, 1500);
      expect(find.text('Password changed'), findsOneWidget);
      await t.tap(find.text('Sign in').last);
      await wait(t, 1200);

      // back on Login with the email filled in; the new password works
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.text('company@internship.so'), findsOneWidget);
      final res = MockBackend.instance.handle(
          'POST', '/auth/login', {}, {'email': 'company@internship.so', 'password': 'newpass123', 'role': 'company'}, null);
      expect(res.statusCode, 200);
      await unmount(t);
    });
  }
}
