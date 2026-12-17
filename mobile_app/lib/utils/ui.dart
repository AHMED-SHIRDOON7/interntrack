import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

export 'category_style.dart';
export 'validators.dart';

/// Root messenger: lets us show a snackbar even after the screen that
/// triggered it was popped (e.g. after logout).
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Root navigator: lets the app return to Login from anywhere (e.g. when the session expires).
final rootNavigatorKey = GlobalKey<NavigatorState>();

// =============================================================
//  STATUS  →  tone (status colours) + icon + English label
//  success = green, pending = amber, error = red, neutral = grey outline
// =============================================================
enum StatusTone { success, pending, neutral, error }

StatusTone statusTone(String status) => switch (status) {
      'selected' || 'approved' || 'completed' || 'ongoing' || 'open' || 'active' || 'verified' => StatusTone.success,
      'pending' || 'submitted' || 'shortlisted' || 'needs_revision' || 'pending_approval' || 'interview' =>
        StatusTone.pending,
      'rejected' || 'blocked' || 'terminated' => StatusTone.error,
      _ => StatusTone.neutral, // withdrawn, closed, expired
    };

IconData statusIcon(String status) => switch (status) {
      'selected' => Icons.emoji_events_rounded,
      'approved' => Icons.verified_rounded,
      'verified' => Icons.verified_user_rounded,
      'completed' => Icons.task_alt_rounded,
      'ongoing' => Icons.play_circle_rounded,
      'open' => Icons.lock_open_rounded,
      'active' => Icons.check_circle_rounded,
      'pending' => Icons.hourglass_top_rounded,
      'pending_approval' => Icons.pending_actions_rounded,
      'submitted' => Icons.upload_rounded,
      'shortlisted' => Icons.star_rounded,
      'interview' => Icons.event_available_rounded,
      'needs_revision' => Icons.edit_note_rounded,
      'withdrawn' => Icons.undo_rounded,
      'closed' => Icons.lock_rounded,
      'expired' => Icons.event_busy_rounded,
      'rejected' => Icons.cancel_rounded,
      'blocked' => Icons.block_rounded,
      'terminated' => Icons.stop_circle_rounded,
      _ => Icons.info_rounded,
    };

Color statusColor(BuildContext context, String status) {
  final t = context.tokens;
  return switch (statusTone(status)) {
    StatusTone.success => t.success,
    StatusTone.pending => t.pending,
    StatusTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
    StatusTone.error => t.error,
  };
}

String statusLabel(String status) => switch (status) {
      'pending' => 'Pending',
      'shortlisted' => 'Shortlisted',
      'interview' => 'Interview',
      'selected' => 'Selected',
      'rejected' => 'Rejected',
      'withdrawn' => 'Withdrawn',
      'pending_approval' => 'Pending approval',
      'ongoing' => 'Ongoing',
      'completed' => 'Completed',
      'terminated' => 'Terminated',
      'submitted' => 'Submitted',
      'approved' => 'Approved',
      'needs_revision' => 'Needs revision',
      'open' => 'Open',
      'closed' => 'Closed',
      'expired' => 'Expired',
      'active' => 'Active',
      'verified' => 'Verified',
      'blocked' => 'Blocked',
      _ => status,
    };

String workTypeLabel(String? t) => switch (t) {
      'onsite' => 'Onsite',
      'remote' => 'Remote',
      'hybrid' => 'Hybrid',
      _ => t ?? '-',
    };

IconData workTypeIcon(String? t) => switch (t) {
      'remote' => Icons.wifi_rounded,
      'hybrid' => Icons.sync_alt_rounded,
      _ => Icons.apartment_rounded,
    };

String roleLabel(String role) => switch (role) {
      'student' => 'Student',
      'company' => 'Company',
      'coordinator' => 'Coordinator',
      _ => role,
    };

IconData roleIcon(String role) => switch (role) {
      'student' => Icons.school_rounded,
      'company' => Icons.business_rounded,
      _ => Icons.admin_panel_settings_rounded,
    };

String recommendationLabel(String r) => switch (r) {
      'highly_recommended' => 'Highly recommended',
      'recommended' => 'Recommended',
      'not_recommended' => 'Not recommended',
      _ => r,
    };

String criterionLabel(String k) => switch (k) {
      'punctuality' => 'Punctuality',
      'teamwork' => 'Teamwork',
      'technical_skills' => 'Technical skills',
      'communication' => 'Communication',
      'attitude' => 'Attitude',
      _ => k,
    };

String genderLabel(String? g) => switch (g) {
      'male' => 'Male',
      'female' => 'Female',
      _ => '-',
    };

// =============================================================
//  FORMATTING
// =============================================================
String fmtDate(String? s) {
  if (s == null || s.isEmpty) return '-';
  final d = DateTime.tryParse(s);
  return d == null ? s : DateFormat('dd MMM yyyy').format(d);
}

String fmtDateTime(String? s) {
  if (s == null || s.isEmpty) return '-';
  final d = DateTime.tryParse(s);
  return d == null ? s : DateFormat('EEE, dd MMM yyyy · HH:mm').format(d);
}

String fmtTime(String? s) {
  final d = s == null ? null : DateTime.tryParse(s);
  return d == null ? '-' : DateFormat('HH:mm').format(d);
}

String apiDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// "Just now", "5 minutes ago", "2 hours ago", "3 days ago" ...
String timeAgo(String? s) {
  if (s == null || s.isEmpty) return '';
  final d = DateTime.tryParse(s);
  if (d == null) return s;
  final diff = DateTime.now().difference(d);
  if (diff.isNegative || diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} ${diff.inMinutes == 1 ? 'minute' : 'minutes'} ago';
  if (diff.inHours < 24) return '${diff.inHours} ${diff.inHours == 1 ? 'hour' : 'hours'} ago';
  if (diff.inDays < 7) return '${diff.inDays} ${diff.inDays == 1 ? 'day' : 'days'} ago';
  return fmtDate(s);
}

/// "10 days left" / "Closes today" / "Deadline passed"
String deadlineText(int? daysLeft) {
  if (daysLeft == null) return '-';
  if (daysLeft < 0) return 'Deadline passed';
  if (daysLeft == 0) return 'Closes today';
  if (daysLeft == 1) return 'Closes tomorrow';
  return '$daysLeft days left';
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final words = parts.where((p) => !p.endsWith('.')).toList(); // skip titles like "Dr."
  final use = words.isEmpty ? parts : words;
  final first = use.first[0];
  final last = use.length > 1 ? use.last[0] : '';
  return (first + last).toUpperCase();
}

/// "Good morning" / "Good afternoon" / "Good evening"
String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 18) return 'Good afternoon';
  return 'Good evening';
}

// =============================================================
//  FEEDBACK: snackbars, confirm dialogs, actions
// =============================================================
void showMsg(BuildContext? context, String msg, {bool error = false}) {
  final messenger = (context != null && context.mounted ? ScaffoldMessenger.maybeOf(context) : null) ??
      rootMessengerKey.currentState;
  if (messenger == null) return;
  final cs = context != null && context.mounted ? Theme.of(context).colorScheme : null;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: error ? cs?.error : null,
      content: Row(
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
            color: error ? cs?.onError : cs?.inversePrimary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(msg, style: error && cs != null ? TextStyle(color: cs.onError) : null)),
        ],
      ),
    ));
}

/// Runs an API action and shows a success/error snackbar. Returns true on success.
Future<bool> runAction(BuildContext context, Future<String> Function() action) async {
  try {
    final msg = await action();
    if (context.mounted) showMsg(context, msg);
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showMsg(context, e.message, error: true);
  } catch (e) {
    if (context.mounted) showMsg(context, 'Error: $e', error: true);
  }
  return false;
}

/// Confirmation dialog. [destructive] = error-coloured confirm button.
Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  bool destructive = false,
  String confirmLabel = 'Yes',
  String cancelLabel = 'No',
  IconData? icon,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        icon: Icon(icon ?? (destructive ? Icons.warning_amber_rounded : Icons.help_outline_rounded),
            color: destructive ? cs.error : cs.primary, size: 36),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel)),
          FilledButton(
            style: destructive ? FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return r ?? false;
}

/// Logout from anywhere: confirm → clear token → back to Login with a clean navigation stack.
Future<void> confirmLogout(BuildContext context) async {
  final ok = await confirm(
    context,
    'Logout',
    'Are you sure you want to log out of your account?',
    destructive: true,
    confirmLabel: 'Logout',
    icon: Icons.logout_rounded,
  );
  if (!ok || !context.mounted) return;
  final auth = context.read<AuthProvider>();
  Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
  await auth.logout();
  showMsg(null, 'You have logged out. Goodbye!');
}
