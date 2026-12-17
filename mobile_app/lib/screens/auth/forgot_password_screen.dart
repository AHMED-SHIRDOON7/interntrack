import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config.dart';
import '../../services/api_service.dart';
import '../../services/mock_backend.dart' show MockBackend;
import '../../services/repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';

// =============================================================
//  Forgot password (SPEC §4 "Password reset"): 3 steps
//    1. ForgotPasswordScreen  email → POST /auth/forgot
//    2. ResetCodeScreen       6 digit boxes → POST /auth/verify-code (reset token)
//    3. NewPasswordScreen     new password → POST /auth/reset
//  Each step pops with the account's email when the password was changed,
//  so the Login screen gets it back and pre-fills it.
// =============================================================

/// Same lifetimes as the API: the code lives 10 minutes, a new one can be asked after 60 s.
const _codeLifetime = Duration(minutes: 10);
const _resendAfter = Duration(seconds: 60);

/// Header of every step: icon badge, title, short explanation.
class _StepIntro extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  const _StepIntro({required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBadge(icon, size: 52),
        const SizedBox(height: AppSpace.m),
        Text(title, style: t.headlineSmall),
        const SizedBox(height: AppSpace.xs),
        Text(text, style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: AppSpace.l),
      ],
    );
  }
}

String _apiError(Object e) => e is ApiException ? e.message : 'Error: $e';

// ---------------------------------------------------------------
//  1. Email
// ---------------------------------------------------------------
class ForgotPasswordScreen extends StatefulWidget {
  /// The role selected on the Login screen (student | company | coordinator).
  final String role;
  final String initialEmail;
  const ForgotPasswordScreen({super.key, required this.role, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _sending = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    final email = _email.text.trim();
    try {
      final msg = await Repo.forgotPassword(email, widget.role);
      if (!mounted) return;
      showMsg(context, msg);
      final done = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => ResetCodeScreen(email: email, role: widget.role)),
      );
      if (done != null && mounted) Navigator.pop(context, done);
    } catch (e) {
      if (mounted) showMsg(context, _apiError(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StepIntro(
                  icon: Icons.lock_reset_rounded,
                  title: 'Reset your password',
                  text: 'Enter the email of your ${roleLabel(widget.role).toLowerCase()} account. '
                      'We will send you a 6-digit code.',
                ),
                AppField(
                  controller: _email,
                  label: 'Email',
                  icon: Icons.alternate_email_rounded,
                  keyboard: TextInputType.emailAddress,
                  action: TextInputAction.done,
                  onSubmitted: (_) => _send(),
                  validator: V.email,
                ),
                const SizedBox(height: AppSpace.xs),
                LoadingButton(label: 'Send code', icon: Icons.send_rounded, loading: _sending, onPressed: _send),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------
//  2. Code (6 boxes, countdown, resend)
// ---------------------------------------------------------------
class ResetCodeScreen extends StatefulWidget {
  final String email;
  final String role;
  const ResetCodeScreen({super.key, required this.email, required this.role});

  @override
  State<ResetCodeScreen> createState() => _ResetCodeScreenState();
}

class _ResetCodeScreenState extends State<ResetCodeScreen> {
  final _codeKey = GlobalKey<_CodeBoxesState>();
  late DateTime _sentAt;
  int _ticks = 0;
  Timer? _timer;
  bool _verifying = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _sentAt = DateTime.now();
    _ticks = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _ticks++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Seconds counted by the timer, or the wall clock when that is further (the app was in the background).
  Duration get _elapsed {
    final wall = DateTime.now().difference(_sentAt);
    final counted = Duration(seconds: _ticks);
    return wall > counted ? wall : counted;
  }
  Duration get _left {
    final l = _codeLifetime - _elapsed;
    return l.isNegative ? Duration.zero : l;
  }

  bool get _expired => _left == Duration.zero;
  bool get _canResend => _elapsed >= _resendAfter;

  static String _mmss(Duration d) => '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _verify(String code) async {
    if (_verifying || code.length != 6) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final token = await Repo.verifyResetCode(widget.email, widget.role, code);
      if (!mounted) return;
      final done = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => NewPasswordScreen(resetToken: token, email: widget.email)),
      );
      if (done != null && mounted) Navigator.pop(context, done);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _apiError(e));
      _codeKey.currentState?.clear();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      final msg = await Repo.forgotPassword(widget.email, widget.role);
      if (!mounted) return;
      showMsg(context, msg);
      _codeKey.currentState?.clear();
      _startTimer();
    } catch (e) {
      if (mounted) showMsg(context, _apiError(e), error: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final wait = _resendAfter - _elapsed;
    return Scaffold(
      appBar: AppBar(title: const Text('Enter code')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StepIntro(
                icon: Icons.mark_email_read_outlined,
                title: 'Check your email',
                text: 'If ${widget.email} is registered, we sent a 6-digit code to it. Enter it below.',
              ),
              if (AppConfig.useMockData && MockBackend.instance.lastResetCode != null) ...[
                NoticeCard(
                  icon: Icons.science_outlined,
                  title: 'Demo mode: no email is sent',
                  message: 'Your code is ${MockBackend.instance.lastResetCode}',
                ),
                const SizedBox(height: AppSpace.m),
              ],
              _CodeBoxes(key: _codeKey, enabled: !_verifying && !_expired, onCompleted: _verify),
              const SizedBox(height: AppSpace.s),
              if (_error != null)
                Text(_error!, key: const ValueKey('reset-code-error'), style: t.bodySmall?.copyWith(color: cs.error)),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: [
                  Icon(_expired ? Icons.timer_off_outlined : Icons.timer_outlined,
                      size: 18, color: _expired ? cs.error : cs.onSurfaceVariant),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Text(
                      _expired ? 'The code has expired. Ask for a new code.' : 'Code expires in ${_mmss(_left)}',
                      style: t.bodyMedium?.copyWith(color: _expired ? cs.error : cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.l),
              LoadingButton(
                label: 'Verify code',
                icon: Icons.verified_outlined,
                loading: _verifying,
                onPressed: _expired ? null : () => _verify(_codeKey.currentState?.code ?? ''),
              ),
              const SizedBox(height: AppSpace.xs),
              Center(
                child: TextButton.icon(
                  icon: _resending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(_canResend ? 'Resend code' : 'Resend code in ${wait.inSeconds + 1} s'),
                  onPressed: _canResend && !_resending ? _resend : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Six one-digit boxes: typing moves to the next box, backspace on an empty box goes back,
/// pasting (or SMS/e-mail autofill of) the whole code fills every box.
class _CodeBoxes extends StatefulWidget {
  final bool enabled;
  final ValueChanged<String> onCompleted;
  const _CodeBoxes({super.key, required this.enabled, required this.onCompleted});

  @override
  State<_CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<_CodeBoxes> {
  static const _n = 6;
  final _ctrls = List.generate(_n, (_) => TextEditingController());
  late final List<FocusNode> _nodes = List.generate(_n, (i) => FocusNode(onKeyEvent: (_, e) => _onKey(i, e)));

  String get code => _ctrls.map((c) => c.text).join();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _nodes.first.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final f in _nodes) {
      f.dispose();
    }
    super.dispose();
  }

  void clear() {
    for (final c in _ctrls) {
      c.clear();
    }
    setState(() {});
    if (widget.enabled) _nodes.first.requestFocus();
  }

  KeyEventResult _onKey(int i, KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.backspace && _ctrls[i].text.isEmpty && i > 0) {
      _ctrls[i - 1].clear();
      _nodes[i - 1].requestFocus();
      setState(() {});
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onChanged(int i, String v) {
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      // paste / autofill: spread the digits from this box on
      final start = digits.length >= _n ? 0 : i;
      final take = digits.length >= _n ? digits.substring(0, _n) : digits;
      for (var k = 0; k < take.length && start + k < _n; k++) {
        _ctrls[start + k].text = take[k];
      }
      final next = (start + take.length).clamp(0, _n - 1);
      _nodes[next].requestFocus();
    } else {
      _ctrls[i].text = digits;
      if (digits.isNotEmpty && i < _n - 1) _nodes[i + 1].requestFocus();
      if (digits.isEmpty && i > 0) _nodes[i - 1].requestFocus();
    }
    setState(() {});
    if (code.length == _n) widget.onCompleted(code);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, box) {
      const gap = AppSpace.xs;
      final size = ((box.maxWidth - gap * (_n - 1)) / _n).clamp(36.0, 56.0);
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _n; i++) ...[
            if (i > 0) const SizedBox(width: gap),
            SizedBox(
              width: size,
              height: size * 1.15,
              child: TextField(
                key: ValueKey('code-box-$i'),
                controller: _ctrls[i],
                focusNode: _nodes[i],
                enabled: widget.enabled,
                autofillHints: i == 0 ? const [AutofillHints.oneTimeCode] : null,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                // no maxLength: a paste must arrive whole so it can be spread over the boxes
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                  filled: true,
                  fillColor: _ctrls[i].text.isEmpty ? cs.surface : cs.primary.withValues(alpha: 0.08),
                ),
                onTap: () => _ctrls[i].selection = TextSelection(baseOffset: 0, extentOffset: _ctrls[i].text.length),
                onChanged: (v) => _onChanged(i, v),
              ),
            ),
          ],
        ],
      );
    });
  }
}

// ---------------------------------------------------------------
//  3. New password
// ---------------------------------------------------------------
class NewPasswordScreen extends StatefulWidget {
  final String resetToken;
  final String email;
  const NewPasswordScreen({super.key, required this.resetToken, required this.email});

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final msg = await Repo.resetPassword(widget.resetToken, _new.text);
      if (!mounted) return;
      await showSuccess(context, title: 'Password changed', message: msg, button: 'Sign in');
      if (mounted) Navigator.pop(context, widget.email);
    } catch (e) {
      if (mounted) showMsg(context, _apiError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New password')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _StepIntro(
                  icon: Icons.password_rounded,
                  title: 'Choose a new password',
                  text: 'Use at least 6 characters. You will sign in with it from now on.',
                ),
                PasswordField(controller: _new, label: 'New password', validator: V.password),
                PasswordField(
                  controller: _confirm,
                  label: 'Confirm new password',
                  action: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  validator: V.confirm(() => _new.text),
                ),
                const SizedBox(height: AppSpace.xs),
                LoadingButton(label: 'Reset password', icon: Icons.check_rounded, loading: _saving, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
