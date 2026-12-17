import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'models/models.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/company/company_shell.dart';
import 'screens/coordinator/coordinator_shell.dart';
import 'screens/splash_screen.dart';
import 'screens/student/student_shell.dart';
import 'services/server_config.dart';
import 'theme/app_theme.dart';
import 'utils/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ServerConfig.load(); // saved Server URL + demo mode, read before the first request
  final themeMode = await ThemeProvider.loadSaved();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider()
            ..onSessionExpired = () {
              // any 401: token already cleared → close every open screen, RootGate shows Login
              rootNavigatorKey.currentState?.popUntil((r) => r.isFirst);
              showMsg(null, AuthProvider.sessionExpiredMessage, error: true);
            }
            ..init(),
        ),
        ChangeNotifierProvider(create: (_) => ThemeProvider(themeMode)),
      ],
      child: const InternTrackApp(),
    ),
  );
}

class InternTrackApp extends StatelessWidget {
  const InternTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeProvider>().mode;
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      themeAnimationDuration: const Duration(milliseconds: 350),
      scaffoldMessengerKey: rootMessengerKey,
      navigatorKey: rootNavigatorKey,
      // keep layouts safe with very large system fonts
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      home: const AppEntry(),
    );
  }
}

/// Splash (~1 s or tap to skip; also waits for the saved session) → RootGate.
class AppEntry extends StatefulWidget {
  const AppEntry({super.key});

  @override
  State<AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends State<AppEntry> {
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    final initializing = context.select<AuthProvider, bool>((a) => a.initializing);
    final Widget child = (!_splashDone || initializing)
        ? SplashScreen(key: const ValueKey('splash'), onDone: () => setState(() => _splashDone = true))
        : const RootGate(key: ValueKey('root'));
    return AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: child);
  }
}

/// Decides which screen to show from login state and role.
/// Each role has its own shell (student / company / coordinator).
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final Widget child = switch (user?.role) {
      Roles.student => const StudentShell(),
      Roles.company => const CompanyShell(),
      Roles.coordinator => const CoordinatorShell(),
      _ => const LoginScreen(),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: KeyedSubtree(key: ValueKey('${user?.role}-${user?.id}'), child: child),
    );
  }
}
