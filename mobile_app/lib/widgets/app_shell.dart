import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/common/about_screen.dart';
import '../screens/common/announcements_screen.dart';
import '../screens/common/notifications_screen.dart';
import '../screens/common/profile_screen.dart';
import '../screens/common/settings_screen.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/ui.dart';
import 'common.dart';
import '../services/data_sync.dart';

/// One bottom-navigation tab.
class ShellTab {
  final String title;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
  /// Short label for the bottom bar (defaults to [title]); keeps 4 tabs readable at 360 px.
  final String? nav;
  const ShellTab(this.title, this.icon, this.selectedIcon, this.page, {this.nav});
}

/// Extra drawer entry for a role (e.g. Saved, CV, Students, Categories).
class DrawerLink {
  final String title;
  final IconData icon;
  final WidgetBuilder builder;
  const DrawerLink(this.title, this.icon, this.builder);
}

/// Shared layout for all 3 roles (SPEC section 6 "App shell"):
/// AppBar (title + subtitle, bell badge, avatar menu) · bottom NavigationBar ·
/// Drawer (gradient header, role menu, Announcements, Settings, dark mode, About, Logout).
class AppShell extends StatefulWidget {
  final List<ShellTab> tabs;
  final List<DrawerLink> drawerLinks;
  const AppShell({super.key, required this.tabs, this.drawerLinks = const []});

  /// Lets pages inside the shell switch tab or refresh the bell badge.
  static AppShellState? of(BuildContext context) => context.findAncestorStateOfType<AppShellState>();

  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell> {
  int _index = 0;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    refreshBadge();
    DataSync.instance.addListener(refreshBadge); // any change (e.g. notifications read) → new count
  }

  @override
  void dispose() {
    DataSync.instance.removeListener(refreshBadge);
    super.dispose();
  }

  /// Reads unread_notifications from /dashboard.
  Future<void> refreshBadge() async {
    try {
      final d = await Repo.dashboard();
      final n = int.tryParse('${d['unread_notifications'] ?? 0}') ?? 0;
      if (mounted && n != _unread) setState(() => _unread = n);
    } catch (_) {
      // badge is not critical
    }
  }

  void goTo(int i) {
    if (i < 0 || i >= widget.tabs.length) return;
    setState(() => _index = i);
    refreshBadge();
  }

  /// Opens a page on top of the shell and refreshes the badge when back.
  Future<T?> open<T>(Widget page) async {
    final r = await Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));
    refreshBadge();
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) return const SizedBox.shrink(); // logging out
    final cs = Theme.of(context).colorScheme;
    final tab = widget.tabs[_index];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(tab.title, key: ValueKey(tab.title), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Text(user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => open(const NotificationsScreen()),
            icon: Badge(
              isLabelVisible: _unread > 0,
              label: Text(_unread > 99 ? '99+' : '$_unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Account',
            offset: const Offset(0, 52),
            onSelected: (v) {
              switch (v) {
                case 'profile':
                  open(const ProfileScreen());
                case 'settings':
                  open(const SettingsScreen());
                case 'logout':
                  confirmLogout(context);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(user.email, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'profile',
                child: ListTile(leading: Icon(Icons.person_outline_rounded), title: Text('Profile')),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(leading: Icon(Icons.settings_outlined), title: Text('Settings')),
              ),
              PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  leading: Icon(Icons.logout_rounded, color: cs.error),
                  title: Text('Logout', style: TextStyle(color: cs.error)),
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AppAvatar(name: user.name, photo: user.photo, size: AvatarSize.s),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      drawer: _AppDrawer(shell: this, user: user, unread: _unread),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: 0.98, end: 1.0).animate(a), child: child),
        ),
        // page is rebuilt on every tab switch so its data is always fresh
        child: KeyedSubtree(key: ValueKey(_index), child: tab.page),
      ),
      // labels are short; cap their scaling so 4 tabs never overflow on small phones
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: goTo,
        animationDuration: const Duration(milliseconds: 500),
        destinations: [
          for (final t in widget.tabs)
            NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: t.nav ?? t.title),
          ],
        ),
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  final AppShellState shell;
  final AppUser user;
  final int unread;
  const _AppDrawer({required this.shell, required this.user, required this.unread});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final themeP = context.watch<ThemeProvider>();
    final tabs = shell.widget.tabs;
    void openPage(Widget page) {
      Navigator.pop(context);
      shell.open(page);
    }

    var k = 0;
    Widget item(Widget w) => w.animate(delay: (30 * k++).ms).fadeIn(duration: 250.ms).slideX(begin: -0.08);

    return Drawer(
      child: Column(
        children: [
          // ---------- gradient header ----------
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.only(topRight: Radius.circular(28)),
            ),
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(name: user.name, photo: user.photo, size: AvatarSize.l, inverted: true),
                const SizedBox(height: 14),
                Text(user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5)),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  Pill(roleLabel(user.role), icon: roleIcon(user.role), onGradient: true),
                  if (user.isPending) const Pill('Pending', icon: Icons.hourglass_top_rounded, onGradient: true),
                ]),
              ],
            ),
          ),
          // ---------- menu ----------
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              children: [
                for (var i = 0; i < tabs.length; i++)
                  item(ListTile(
                    leading: Icon(i == shell._index ? tabs[i].selectedIcon : tabs[i].icon),
                    title: Text(tabs[i].title),
                    selected: i == shell._index,
                    onTap: () {
                      Navigator.pop(context);
                      shell.goTo(i);
                    },
                  )),
                for (final l in shell.widget.drawerLinks)
                  item(ListTile(leading: Icon(l.icon), title: Text(l.title), onTap: () => openPage(l.builder(context)))),
                const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider()),
                item(ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Notifications'),
                  trailing: unread > 0
                      ? Badge(label: Text('$unread'), largeSize: 22, padding: const EdgeInsets.symmetric(horizontal: 8))
                      : null,
                  onTap: () => openPage(const NotificationsScreen()),
                )),
                // students & companies read announcements here (the coordinator manages them from its role menu)
                if (!user.isCoordinator)
                  item(ListTile(
                  leading: const Icon(Icons.campaign_outlined),
                  title: const Text('Announcements'),
                  onTap: () => openPage(const AnnouncementsScreen()),
                )),
                item(ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('Profile'),
                  onTap: () => openPage(const ProfileScreen()),
                )),
                item(ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Settings'),
                  onTap: () => openPage(const SettingsScreen()),
                )),
                item(SwitchListTile(
                  secondary: Icon(themeP.isDark(context) ? Icons.dark_mode_rounded : Icons.dark_mode_outlined),
                  title: const Text('Dark mode'),
                  value: themeP.isDark(context),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
                  onChanged: (v) => themeP.setMode(v ? ThemeMode.dark : ThemeMode.light),
                )),
                item(ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About'),
                  onTap: () => openPage(const AboutScreen()),
                )),
              ],
            ),
          ),
          const Divider(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: ListTile(
                leading: Icon(Icons.logout_rounded, color: cs.error),
                title: Text('Logout', style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(context);
                  confirmLogout(shell.context); // drawer context is gone after pop
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
