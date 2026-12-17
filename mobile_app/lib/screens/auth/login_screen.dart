import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config.dart';
import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../common/server_settings_screen.dart';
import 'forgot_password_screen.dart';
import 'register_company_screen.dart';
import 'register_student_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _rememberKey = 'remember_login';
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _role = Roles.student;
  bool _remember = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  /// Saved as "role|email".
  Future<void> _loadRemembered() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_rememberKey);
    if (saved == null || !mounted) return;
    final parts = saved.split('|');
    if (parts.length == 2 && Roles.all.contains(parts[0])) {
      setState(() {
        _role = parts[0];
        _email.text = parts[1];
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_remember) {
        await prefs.setString(_rememberKey, '$_role|${_email.text.trim()}');
      } else {
        await prefs.remove(_rememberKey);
      }
      if (!mounted) return;
      await context.read<AuthProvider>().login(_email.text.trim(), _password.text, _role);
      showMsg(null, 'Welcome back! You have logged in successfully.');
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message, error: true);
    } catch (e) {
      if (mounted) showMsg(context, 'Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// "Forgot password?": uses the role selected above; comes back with the email when the password was changed.
  Future<void> _forgot() async {
    FocusScope.of(context).unfocus();
    final role = _role;
    final email = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => ForgotPasswordScreen(role: role, initialEmail: _email.text.trim())),
    );
    if (email == null || !mounted) return;
    setState(() {
      _role = role;
      _email.text = email;
      _password.clear();
    });
    showMsg(context, 'Password changed. Sign in with your new password.');
  }

  void _fill(String role, String email, String password) {
    setState(() {
      _role = role;
      _email.text = email;
      _password.text = password;
    });
    _form.currentState?.validate();
  }

  void _openRegister() {
    showAppSheet(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHeader(
            title: 'Create account',
            subtitle: 'Choose an account type. Coordinator accounts cannot be registered.',
            icon: Icons.person_add_alt_1_rounded,
          ),
          _RegisterOption(
            icon: Icons.school_rounded,
            title: 'Student',
            subtitle: 'Find and apply for internships, track your progress',
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterStudentScreen()));
            },
          ),
          const SizedBox(height: 10),
          _RegisterOption(
            icon: Icons.business_rounded,
            title: 'Company',
            subtitle: 'Post internships, select and evaluate interns',
            onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterCompanyScreen()));
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ---------- solid header ----------
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 28, 24, 52),
              decoration: BoxDecoration(
                color: context.tokens.header,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(22)),
                    child: Icon(Icons.work_history_rounded, size: 38, color: context.tokens.header),
                  ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
                  const SizedBox(height: 14),
                  const Text(AppConfig.appName,
                      style: TextStyle(color: AppColors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${AppConfig.agencyName} · Internship Placement',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.white.withValues(alpha: 0.85), fontSize: 13)),
                ],
              ),
            ),
            // ---------- form card ----------
            Transform.translate(
              offset: const Offset(0, -30),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
                    child: Form(
                      key: _form,
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Sign in', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                            Text('Choose your role, then enter your email and password',
                                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                            const SizedBox(height: 16),
                            _RoleSelector(value: _role, onChanged: (r) => setState(() => _role = r)),
                            const SizedBox(height: 18),
                            AppField(
                              controller: _email,
                              label: 'Email',
                              icon: Icons.alternate_email_rounded,
                              keyboard: TextInputType.emailAddress,
                              autofill: const [AutofillHints.email],
                              validator: V.email,
                            ),
                            PasswordField(
                              controller: _password,
                              action: TextInputAction.done,
                              onSubmitted: (_) => _login(),
                              validator: (v) => V.required(v, 'Password'),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                key: const ValueKey('forgot-password'),
                                onPressed: _forgot,
                                child: const Text('Forgot password?', style: TextStyle(fontSize: 13)),
                              ),
                            ),
                            Row(
                              children: [
                                Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v ?? false)),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => _remember = !_remember),
                                    child: const Text('Remember me', style: TextStyle(fontSize: 13)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            LoadingButton(label: 'Sign in', icon: Icons.login_rounded, loading: _loading, onPressed: _login),
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('Don\'t have an account?', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                                TextButton(onPressed: _openRegister, child: const Text('Create account')),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08, curve: Curves.easeOutCubic),
            ),
            Transform.translate(
              offset: const Offset(0, -20),
              child: _TestAccounts(onPick: _fill).animate().fadeIn(delay: 250.ms),
            ),
            Transform.translate(
              offset: const Offset(0, -28),
              child: Center(
                child: TextButton.icon(
                  icon: Icon(AppConfig.useMockData ? Icons.science_outlined : Icons.dns_outlined, size: 16),
                  label: Text(
                    AppConfig.useMockData ? 'Demo mode · Server settings' : 'Server: ${Uri.tryParse(AppConfig.baseUrl)?.host ?? '?'} · Change',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  onPressed: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ServerSettingsScreen()));
                    if (mounted) setState(() {});
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// Animated 3-way role selector (Student / Company / Coordinator).
class _RoleSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _RoleSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(AppRadius.button + 2)),
      child: Row(
        children: [
          for (final r in Roles.all)
            Expanded(
              child: Semantics(
                button: true,
                selected: r == value,
                label: roleLabel(r),
                child: GestureDetector(
                  onTap: () => onChanged(r),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    decoration: BoxDecoration(
                      color: r == value ? cs.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.button - 2),
                      boxShadow: r == value
                          ? [BoxShadow(color: cs.primary.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))]
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: r == value ? 1.12 : 1,
                          duration: const Duration(milliseconds: 250),
                          child: Icon(roleIcon(r), size: 22, color: r == value ? cs.onPrimary : cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            roleLabel(r),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: r == value ? cs.onPrimary : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RegisterOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _RegisterOption({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: cs.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(subtitle, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Test accounts: one tap fills the login form (demo data, or the seeded MySQL accounts).
class _TestAccounts extends StatelessWidget {
  final void Function(String role, String email, String password) onPick;
  const _TestAccounts({required this.onPick});

  static const _real = [
    ('Student · Alta', Roles.student, 'alta@gmail.com', '123'),
    ('Company · Alta', Roles.company, 'alta@gmail.com', '123'),
    ('Coordinator · Alta', Roles.coordinator, 'alta@gmail.com', '123'),
  ];

  static const _accounts = [
    ('Student', Roles.student, 'student@internship.so', 'password123'),
    ('Student (pending)', Roles.student, 'pending.student@internship.so', 'password123'),
    ('Company', Roles.company, 'company@internship.so', 'password123'),
    ('Company (pending)', Roles.company, 'pending.company@internship.so', 'password123'),
    ('Coordinator', Roles.coordinator, 'coordinator@agency.so', 'admin123'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.science_outlined, size: 16, color: cs.onSurfaceVariant),
              const SizedBox(width: 6),
              Flexible(
                child: Text(AppConfig.useMockData ? 'Demo mode · Test accounts (tap to fill)' : 'Test accounts (tap to fill)',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final a in AppConfig.useMockData ? _accounts : _real)
                ActionChip(
                  avatar: Icon(roleIcon(a.$2), size: 16, color: cs.primary),
                  label: Text(a.$1),
                  onPressed: () => onPick(a.$2, a.$3, a.$4),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
