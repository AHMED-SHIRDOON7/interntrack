import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import 'vacancy_form_screen.dart';

enum VacancyAction { view, edit, applicants, toggle, delete }

/// Shared vacancy actions (list ⋮ menu and detail screen). Each returns true when something changed.
class VacancyActions {
  VacancyActions._();

  static Future<bool> edit(BuildContext context, Internship i) async =>
      await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => VacancyFormScreen(initial: i))) == true;

  static Future<bool> toggle(BuildContext context, Internship i) async {
    final closing = i.isOpen;
    final ok = await confirm(
      context,
      closing ? 'Close this vacancy?' : 'Reopen this vacancy?',
      closing
          ? '"${i.title}" will no longer be visible to students and cannot receive applications.'
          : '"${i.title}" will be visible to students again${i.isExpired ? ' — but its deadline has passed, so edit the deadline first.' : '.'}',
      confirmLabel: closing ? 'Close' : 'Reopen',
      icon: closing ? Icons.lock_rounded : Icons.lock_open_rounded,
    );
    if (!ok || !context.mounted) return false;
    return runAction(context, () => Repo.setInternshipStatus(i.id, closing ? 'closed' : 'open'));
  }

  static Future<bool> delete(BuildContext context, Internship i) async {
    final ok = await confirm(
      context,
      'Delete this vacancy?',
      '"${i.title}" and its ${i.applicants} application(s) will be deleted permanently. '
          'A vacancy with placements cannot be deleted — close it instead.',
      destructive: true,
      confirmLabel: 'Delete',
      icon: Icons.delete_forever_rounded,
    );
    if (!ok || !context.mounted) return false;
    return runAction(context, () => Repo.deleteInternship(i.id));
  }

  /// ⋮ menu items for a vacancy.
  static List<PopupMenuEntry<VacancyAction>> menu(BuildContext context, Internship i, {bool withView = true}) {
    final cs = Theme.of(context).colorScheme;
    PopupMenuItem<VacancyAction> item(VacancyAction a, IconData icon, String label, {bool danger = false}) => PopupMenuItem(
          value: a,
          child: Row(children: [
            Icon(icon, size: 20, color: danger ? cs.error : cs.onSurfaceVariant),
            const SizedBox(width: 12),
            Text(label, style: danger ? TextStyle(color: cs.error) : null),
          ]),
        );
    return [
      if (withView) item(VacancyAction.view, Icons.visibility_outlined, 'View details'),
      item(VacancyAction.applicants, Icons.people_outline_rounded, 'View applicants'),
      item(VacancyAction.edit, Icons.edit_outlined, 'Edit'),
      item(VacancyAction.toggle, i.isOpen ? Icons.lock_outline_rounded : Icons.lock_open_rounded, i.isOpen ? 'Close' : 'Reopen'),
      const PopupMenuDivider(),
      item(VacancyAction.delete, Icons.delete_outline_rounded, 'Delete', danger: true),
    ];
  }

  static String statusOf(Internship i) => i.isOpen && i.isExpired ? 'expired' : i.status;
}
