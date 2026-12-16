import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/models.dart';
import '../services/data_sync.dart';
import '../services/repository.dart';
import '../utils/ui.dart';
import 'cards.dart';
import 'common.dart';

/// Human label for approvals.entity_type.
String entityTypeLabel(String t) => switch (t) {
      'student' => 'Student verification',
      'company' => 'Company approval',
      _ => 'Placement approval',
    };

IconData entityTypeIcon(String t) => switch (t) {
      'student' => Icons.school_rounded,
      'company' => Icons.business_rounded,
      _ => Icons.work_history_rounded,
    };

/// Dialog with a note field. Returns the note (may be empty when not [required]) or null when cancelled.
Future<String?> askNote(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool required = true,
  bool destructive = false,
  String hint = 'Explain the reason…',
  IconData icon = Icons.rate_review_outlined,
}) {
  final ctrl = TextEditingController();
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        icon: Icon(icon, color: destructive ? cs.error : cs.primary, size: 34),
        title: Text(title, textAlign: TextAlign.center),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 14),
              TextFormField(
                controller: ctrl,
                autofocus: true,
                maxLines: 4,
                minLines: 2,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: required ? 'Note *' : 'Note (optional)', hintText: hint, alignLabelWithHint: true),
                validator: required ? (v) => V.minLength(v, 5, 'The note') : null,
              ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: destructive ? FilledButton.styleFrom(backgroundColor: cs.error, foregroundColor: cs.onError) : null,
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
            },
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  ).whenComplete(ctrl.dispose);
}

/// Leading visual of an approval row: avatar for people/companies, category box for placements.
class ApprovalLeading extends StatelessWidget {
  final Approval a;
  final double size;
  const ApprovalLeading(this.a, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    if (a.entityType == 'placement') return CategoryIconBox(icon: a.categoryIcon, color: a.categoryColor, size: size);
    if (a.entityType == 'company') return CompanyLogo(name: a.displayName, logo: a.photo, size: size);
    return AppAvatar(name: a.displayName, photo: a.photo, size: AvatarSize.m);
  }
}

/// One approval request in a list (coordinator approvals center).
class ApprovalTile extends StatelessWidget {
  final Approval a;
  final VoidCallback onTap;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  const ApprovalTile({super.key, required this.a, required this.onTap, this.onApprove, this.onReject});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ApprovalLeading(a),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (a.subtitle.isNotEmpty)
                            Text(a.subtitle,
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            StatusChip(a.status, small: true),
                            Text(a.isPending ? 'Requested ${timeAgo(a.createdAt)}' : 'Reviewed ${timeAgo(a.reviewedAt ?? a.updatedAt)}',
                                style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                            if (!a.isLatest) const Pill('History', icon: Icons.history_rounded),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
                if (a.note != null) ...[
                  const SizedBox(height: 8),
                  _NoteLine(a.note!, rejected: a.status == 'rejected'),
                ],
                if (a.isPending && (onApprove != null || onReject != null)) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
                          onPressed: onReject,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onApprove,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteLine extends StatelessWidget {
  final String note;
  final bool rejected;
  const _NoteLine(this.note, {this.rejected = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = rejected ? cs.error : cs.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.sticky_note_2_outlined, size: 16, color: accent),
          const SizedBox(width: 6),
          Expanded(child: Text(note, style: const TextStyle(fontSize: 12.5, height: 1.35))),
        ],
      ),
    );
  }
}

/// Read-only approval status for students and companies (GET /my/approvals):
/// the account verification/approval + the approvals of their placements, with the coordinator's notes.
class MyApprovalsCard extends StatefulWidget {
  /// Only placement approvals (used on "My Internship").
  final bool placementsOnly;
  const MyApprovalsCard({super.key, this.placementsOnly = false});

  @override
  State<MyApprovalsCard> createState() => _MyApprovalsCardState();
}

class _MyApprovalsCardState extends State<MyApprovalsCard> with AutoRefresh {
  late Future<List<Approval>> _future = Repo.myApprovals();

  @override
  Future<void> reloadData() async {
    final f = Repo.myApprovals();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<List<Approval>>(
      future: _future,
      builder: (context, snap) {
        Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
        } else if (snap.hasError) {
          body = ListTile(
            leading: Icon(Icons.cloud_off_rounded, color: cs.error),
            title: const Text('Could not load the approval status'),
            trailing: TextButton(onPressed: refresh, child: const Text('Retry')),
          );
        } else {
          final all = snap.data!;
          final account = widget.placementsOnly ? null : all.where((a) => a.entityType != 'placement').firstOrNull;
          final placements = all.where((a) => a.entityType == 'placement').toList();
          final history = widget.placementsOnly ? <Approval>[] : all.where((a) => a.entityType != 'placement' && a != account).toList();
          if (account == null && placements.isEmpty) {
            body = Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(widget.placementsOnly ? 'No placement approvals yet.' : 'No approval requests yet.',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            );
          } else {
            body = Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (account != null) _ApprovalLine(a: account, title: entityTypeLabel(account.entityType)),
                  for (final h in history) _ApprovalLine(a: h, title: 'Earlier request', compact: true),
                  if (placements.isNotEmpty && account != null) const Divider(height: 18),
                  for (final p in placements) _ApprovalLine(a: p, title: p.internshipTitle ?? 'Placement', subtitle: p.subtitle),
                ],
              ),
            );
          }
        }
        return Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
                child: Row(children: [
                  Icon(Icons.fact_check_outlined, size: 19, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.placementsOnly ? 'Placement approvals' : 'Approval status',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  IconButton(tooltip: 'Refresh', visualDensity: VisualDensity.compact, onPressed: refresh, icon: const Icon(Icons.refresh_rounded, size: 20)),
                ]),
              ),
              AnimatedSize(duration: const Duration(milliseconds: 250), child: body),
            ],
          ),
        ).animate().fadeIn(duration: 300.ms);
      },
    );
  }
}

class _ApprovalLine extends StatelessWidget {
  final Approval a;
  final String title;
  final String? subtitle;
  final bool compact;
  const _ApprovalLine({required this.a, required this.title, this.subtitle, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final when = a.isPending ? 'Requested ${fmtDate(a.createdAt)}' : 'Reviewed ${fmtDate(a.reviewedAt)}${a.reviewerName == null ? '' : ' by ${a.reviewerName}'}';
    final explain = switch (a.status) {
      'pending' => a.entityType == 'placement'
          ? 'The coordinator is reviewing this placement.'
          : 'The coordinator is reviewing your ${a.entityType == 'student' ? 'account' : 'company'}.',
      'rejected' => a.entityType == 'placement' ? 'This placement was not approved.' : 'Not approved yet — see the note, update your profile and wait for a new review.',
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(entityTypeIcon(a.entityType), size: 18, color: compact ? cs.onSurfaceVariant : statusColor(context, a.status)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: compact ? FontWeight.w500 : FontWeight.w700, fontSize: compact ? 12.5 : 13.5)),
                    if (subtitle != null)
                      Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    Text(when, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusChip(a.status, small: true),
            ],
          ),
          if (!compact && explain != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: Text(explain, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ),
          ],
          if (a.note != null) ...[
            const SizedBox(height: 6),
            Padding(padding: const EdgeInsets.only(left: 26), child: _NoteLine(a.note!, rejected: a.status == 'rejected')),
          ],
        ],
      ),
    );
  }
}
