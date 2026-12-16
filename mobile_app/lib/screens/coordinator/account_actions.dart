import 'package:flutter/material.dart';

import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';

/// Coordinator account actions for students and companies (verify / approve, block, unblock).
class AccountActions {
  AccountActions._();

  /// [isStudent] true = student (pending → verified), false = company (pending → approved).
  static String okStatus(bool isStudent) => isStudent ? 'verified' : 'approved';

  static Future<bool> set(BuildContext context,
      {required bool isStudent, required int id, required String name, required String to}) async {
    final what = isStudent ? 'student' : 'company';
    final bool ok;
    if (to == 'blocked') {
      ok = await confirm(
        context,
        'Block this $what?',
        '$name will be logged out and cannot log in until unblocked.',
        destructive: true,
        confirmLabel: 'Block',
        icon: Icons.block_rounded,
      );
    } else {
      ok = await confirm(
        context,
        isStudent ? 'Verify $name?' : 'Approve $name?',
        isStudent
            ? 'The student will be able to apply for internships.'
            : 'The company will be able to post vacancies and select interns.',
        confirmLabel: isStudent ? 'Verify' : 'Approve',
        icon: isStudent ? Icons.verified_user_rounded : Icons.verified_rounded,
      );
    }
    if (!ok || !context.mounted) return false;
    return runAction(context, () => isStudent ? Repo.setStudentStatus(id, to) : Repo.setCompanyStatus(id, to));
  }

  /// Menu entries matching the current status.
  static List<PopupMenuEntry<String>> menu(BuildContext context, {required bool isStudent, required String status}) {
    final cs = Theme.of(context).colorScheme;
    PopupMenuItem<String> item(String v, IconData icon, String label, {bool danger = false}) => PopupMenuItem(
          value: v,
          child: Row(children: [
            Icon(icon, size: 20, color: danger ? cs.error : cs.onSurfaceVariant),
            const SizedBox(width: 12),
            Text(label, style: danger ? TextStyle(color: cs.error) : null),
          ]),
        );
    return [
      item('view', Icons.person_search_outlined, 'View profile'),
      if (status == 'pending')
        item(okStatus(isStudent), isStudent ? Icons.verified_user_outlined : Icons.verified_outlined,
            isStudent ? 'Verify' : 'Approve'),
      if (status == 'blocked') item(okStatus(isStudent), Icons.lock_open_rounded, 'Unblock'),
      if (status != 'blocked') item('blocked', Icons.block_rounded, 'Block', danger: true),
    ];
  }
}

/// Status card with the visible management buttons (on the public profile screens).
class AccountActionCard extends StatelessWidget {
  final bool isStudent;
  final String status;
  final void Function(String to) onSet;
  const AccountActionCard({super.key, required this.isStudent, required this.status, required this.onSet});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ok = AccountActions.okStatus(isStudent);
    final text = switch (status) {
      'pending' => isStudent ? 'This student is waiting for verification.' : 'This company is waiting for approval.',
      'blocked' => 'This account is blocked and cannot log in.',
      _ => isStudent ? 'Verified student — can apply for internships.' : 'Approved company — can post vacancies.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.admin_panel_settings_outlined, color: cs.primary, size: 20),
            const SizedBox(width: 8),
            const Expanded(child: Text('Account', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            StatusChip(status, small: true),
          ]),
          const SizedBox(height: 6),
          Text(text, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          const SizedBox(height: 12),
          Row(children: [
            if (status != 'blocked')
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
                  onPressed: () => onSet('blocked'),
                  icon: const Icon(Icons.block_rounded, size: 18),
                  label: const Text('Block'),
                ),
              ),
            if (status != 'blocked' && status == 'pending') const SizedBox(width: 10),
            if (status == 'pending' || status == 'blocked')
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onSet(ok),
                  icon: Icon(status == 'blocked' ? Icons.lock_open_rounded : Icons.verified_rounded, size: 18),
                  label: Text(status == 'blocked' ? 'Unblock' : (isStudent ? 'Verify' : 'Approve')),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
