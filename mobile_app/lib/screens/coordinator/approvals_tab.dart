import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/approval_widgets.dart';
import '../../widgets/common.dart';
import '../placements/placement_detail_screen.dart';
import '../../services/data_sync.dart';

/// Coordinator "Approvals center" (SPEC section 7): tabs Students · Companies · Placements with
/// count badges, status filter chips, search, swipe or buttons to approve / reject (note required),
/// detail sheet with the entity, reopen to pending and delete for resolved rows.
class ApprovalsTab extends StatefulWidget {
  const ApprovalsTab({super.key});

  /// Set to 'student' / 'company' / 'placement' (then switch to this tab) to open that list
  /// with the "Pending" filter — used by the dashboard's "Needs attention" row.
  static final focus = ValueNotifier<String?>(null);

  @override
  State<ApprovalsTab> createState() => _ApprovalsTabState();
}

class _ApprovalsTabState extends State<ApprovalsTab> with AutoRefresh, SingleTickerProviderStateMixin {
  static const _types = ['student', 'company', 'placement'];
  static const _statuses = ['pending', 'approved', 'rejected', 'all'];

  final _search = TextEditingController();
  String _status = 'pending';
  late Future<List<Approval>> _future = _load();
  late final TabController _tabs = TabController(length: _types.length, vsync: this);

  @override
  void initState() {
    super.initState();
    ApprovalsTab.focus.addListener(_applyFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyFocus());
  }

  void _applyFocus() {
    final t = ApprovalsTab.focus.value;
    if (t == null || !mounted) return;
    ApprovalsTab.focus.value = null;
    final i = _types.indexOf(t);
    if (i >= 0) _tabs.animateTo(i);
    if (_status != 'pending') {
      _status = 'pending';
      refresh();
    }
  }

  Future<List<Approval>> _load() => Repo.approvals(status: _status == 'all' ? null : _status, q: _search.text.trim());

  @override
  Future<void> reloadData() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
    if (mounted) AppShell.of(context)?.refreshBadge();
  }

  @override
  void dispose() {
    ApprovalsTab.focus.removeListener(_applyFocus);
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  // ---------------- actions ----------------
  Future<bool> _approve(Approval a) async {
    if (a.entityType == 'placement') {
      final ok = await confirm(context, 'Approve placement?',
          '${a.displayName} will start "${a.internshipTitle}". Their other open applications will be withdrawn.',
          confirmLabel: 'Approve', icon: Icons.verified_rounded);
      if (!ok || !mounted) return false;
    }
    final done = await runAction(context, () => Repo.decideApproval(a.id, 'approved'));
    if (done) refresh();
    return done;
  }

  Future<bool> _reject(Approval a) async {
    final note = await askNote(
      context,
      title: 'Reject ${entityTypeLabel(a.entityType).toLowerCase()}?',
      message: a.entityType == 'placement'
          ? 'The placement and the application of ${a.displayName} will be rejected.'
          : '${a.displayName} stays pending and will see your note.',
      confirmLabel: 'Reject',
      destructive: true,
      icon: Icons.cancel_outlined,
    );
    if (note == null || !mounted) return false;
    final done = await runAction(context, () => Repo.decideApproval(a.id, 'rejected', note: note));
    if (done) refresh();
    return done;
  }

  Future<bool> _reopen(Approval a) async {
    final ok = await confirm(
      context,
      'Reopen request?',
      a.entityType == 'placement'
          ? 'The placement goes back to "Pending approval" and the application to "Selected".'
          : 'The ${a.entityType == 'student' ? 'student' : 'company'} goes back to "Pending" until you review it again.',
      confirmLabel: 'Reopen',
      icon: Icons.restart_alt_rounded,
    );
    if (!ok || !mounted) return false;
    final done = await runAction(context, () => Repo.decideApproval(a.id, 'pending'));
    if (done) refresh();
    return done;
  }

  Future<bool> _delete(Approval a) async {
    final ok = await confirm(context, 'Delete record?',
        'This ${statusLabel(a.status).toLowerCase()} request of ${a.displayName} will be removed from the history. The account or placement itself is not changed.',
        destructive: true, confirmLabel: 'Delete', icon: Icons.delete_forever_rounded);
    if (!ok || !mounted) return false;
    final done = await runAction(context, () => Repo.deleteApproval(a.id));
    if (done) refresh();
    return done;
  }

  Future<void> _openDetail(Approval a) async {
    final changed = await showAppSheet<bool>(
      context,
      builder: (_) => _ApprovalDetailSheet(
        id: a.id,
        onApprove: _approve,
        onReject: _reject,
        onReopen: _reopen,
        onDelete: _delete,
      ),
    );
    if (changed == true) refresh();
  }

  // ---------------- UI ----------------
  String _statusLabel(String s) => switch (s) {
        'pending' => 'Pending',
        'approved' => 'Approved',
        'rejected' => 'Rejected',
        _ => 'All',
      };

  String _tabLabel(String t) => switch (t) {
        'student' => 'Students',
        'company' => 'Companies',
        _ => 'Placements',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchField(controller: _search, hint: 'Search name, email, note…', onSearch: refresh),
        ),
        FilterBar(
          values: _statuses,
          selected: _status,
          labelOf: _statusLabel,
          onSelected: (s) {
            _status = s;
            refresh();
          },
        ),
        Expanded(
          child: FutureView<List<Approval>>(
            future: _future,
            onRetry: refresh,
            loading: const ListSkeleton(count: 4),
            builder: (all) => Column(
              children: [
                TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final t in _types)
                      Tab(
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(entityTypeIcon(t), size: 18),
                          const SizedBox(width: 6),
                          Text(_tabLabel(t)),
                          const SizedBox(width: 6),
                          _CountBadge(all.where((a) => a.entityType == t).length,
                              highlight: _status == 'pending' && all.any((a) => a.entityType == t)),
                        ]),
                      ),
                  ],
                ),
                Divider(height: 1, color: cs.outlineVariant),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: [for (final t in _types) _list(all.where((a) => a.entityType == t).toList(), t)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _list(List<Approval> list, String type) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: list.isEmpty
          ? EmptyState(
              icon: _status == 'pending' ? Icons.task_alt_rounded : entityTypeIcon(type),
              title: _status == 'pending' ? 'All caught up' : 'Nothing found',
              message: _status == 'pending'
                  ? 'There are no pending ${_tabLabel(type).toLowerCase()} to review.'
                  : 'No ${_statusLabel(_status).toLowerCase()} ${_tabLabel(type).toLowerCase()} match your filters.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: list.length + (list.any((a) => a.isPending) ? 1 : 0),
              itemBuilder: (_, i) {
                if (list.any((a) => a.isPending)) {
                  if (i == 0) return const _SwipeHint();
                  i--;
                }
                final a = list[i];
                final tile = ApprovalTile(
                  a: a,
                  onTap: () => _openDetail(a),
                  onApprove: () => _approve(a),
                  onReject: () => _reject(a),
                );
                if (!a.isPending) return tile.staggered(i);
                return Dismissible(
                  key: ValueKey('approval-${a.id}-${a.status}'),
                  background: const _SwipeBackground(approve: true),
                  secondaryBackground: const _SwipeBackground(approve: false),
                  // never remove the row here: the list reloads after the action
                  confirmDismiss: (dir) async {
                    if (dir == DismissDirection.startToEnd) {
                      await _approve(a);
                    } else {
                      await _reject(a);
                    }
                    return false;
                  },
                  child: tile,
                ).staggered(i);
              },
            ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final bool highlight;
  const _CountBadge(this.count, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: highlight ? cs.secondary : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$count',
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: highlight ? cs.onSecondary : cs.onSurfaceVariant)),
    );
  }
}

class _SwipeHint extends StatelessWidget {
  const _SwipeHint();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(Icons.swipe_rounded, size: 16, color: cs.onSurfaceVariant),
        const SizedBox(width: 6),
        Expanded(
          child: Text('Swipe right to approve, left to reject. Tap a card for details.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ),
      ]),
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  final bool approve;
  const _SwipeBackground({required this.approve});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = approve ? cs.primary : cs.error;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      alignment: approve ? Alignment.centerLeft : Alignment.centerRight,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(approve ? Icons.check_circle_rounded : Icons.cancel_rounded, color: approve ? cs.onPrimary : cs.onError),
          const SizedBox(width: 8),
          Text(approve ? 'Approve' : 'Reject',
              style: TextStyle(color: approve ? cs.onPrimary : cs.onError, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Bottom sheet: the approval row + the entity's details + actions. Pops with true after a change.
class _ApprovalDetailSheet extends StatefulWidget {
  final int id;
  final Future<bool> Function(Approval) onApprove, onReject, onReopen, onDelete;
  const _ApprovalDetailSheet({
    required this.id,
    required this.onApprove,
    required this.onReject,
    required this.onReopen,
    required this.onDelete,
  });

  @override
  State<_ApprovalDetailSheet> createState() => _ApprovalDetailSheetState();
}

class _ApprovalDetailSheetState extends State<_ApprovalDetailSheet> {
  late Future<Approval> _future = Repo.approval(widget.id);

  Future<void> _run(Future<bool> Function(Approval) action, Approval a) async {
    final ok = await action(a);
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Approval>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
              padding: EdgeInsets.symmetric(vertical: 24), child: Column(children: [SkeletonCard(), SkeletonCard()]));
        }
        if (snap.hasError) {
          return SizedBox(
            height: 320,
            child: ErrorState(
                message: snap.error.toString(),
                onRetry: () => setState(() {
                      _future = Repo.approval(widget.id);
                    })),
          );
        }
        return _content(context, snap.data!);
      },
    );
  }

  Widget _content(BuildContext context, Approval a) {
    final cs = Theme.of(context).colorScheme;
    final rows = <Widget>[];
    final s = a.student;
    final c = a.company;
    final p = a.placement;
    if (s != null) {
      rows.addAll([
        InfoRow(Icons.alternate_email_rounded, 'Email', s.email),
        InfoRow(Icons.phone_outlined, 'Phone', s.phone),
        InfoRow(Icons.account_balance_outlined, 'Institution', s.institution),
        InfoRow(Icons.menu_book_outlined, 'Faculty · Department', [s.faculty, s.department].whereType<String>().join(' · ')),
        InfoRow(Icons.stairs_outlined, 'Year · GPA',
            '${s.level == null ? '-' : 'Year ${s.level}'} · GPA ${s.gpa?.toStringAsFixed(2) ?? '-'}'),
        InfoRow(Icons.psychology_outlined, 'Skills', s.skills.join(', ')),
        InfoRow(Icons.description_outlined, 'CV', s.cvFile ?? 'No CV uploaded'),
        InfoRow(Icons.verified_user_outlined, 'Account status', statusLabel(s.status)),
      ]);
    } else if (c != null) {
      rows.addAll([
        InfoRow(Icons.category_outlined, 'Industry', c.industry),
        InfoRow(Icons.person_outline_rounded, 'Contact person', c.contactPerson),
        InfoRow(Icons.alternate_email_rounded, 'Email', c.email),
        InfoRow(Icons.phone_outlined, 'Phone', c.phone),
        InfoRow(Icons.place_outlined, 'Address', c.address),
        InfoRow(Icons.language_rounded, 'Website', c.website),
        if (c.description != null) InfoRow(Icons.notes_rounded, 'About', c.description),
        InfoRow(Icons.verified_user_outlined, 'Company status', statusLabel(c.status)),
      ]);
    } else if (p != null) {
      rows.addAll([
        InfoRow(Icons.work_outline_rounded, 'Internship', p.internshipTitle),
        InfoRow(Icons.business_rounded, 'Company', p.companyName),
        InfoRow(Icons.school_outlined, 'Institution', p.institution),
        InfoRow(
            Icons.event_rounded, 'Planned dates', '${fmtDate(p.startDate)} – ${fmtDate(p.endDate)} (${p.durationWeeks} weeks)'),
        InfoRow(Icons.supervisor_account_rounded, 'Workplace supervisor', p.workplaceSupervisor ?? 'Not assigned yet'),
        InfoRow(Icons.flag_outlined, 'Placement status', statusLabel(p.status)),
      ]);
    } else {
      rows.add(InfoRow(Icons.help_outline_rounded, 'Record', 'The ${a.entityType} no longer exists.'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: a.displayName, subtitle: entityTypeLabel(a.entityType), icon: entityTypeIcon(a.entityType)),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(child: Text('Request', style: TextStyle(fontWeight: FontWeight.w700))),
                  StatusChip(a.status, small: true),
                ]),
                const SizedBox(height: 6),
                InfoRow(Icons.schedule_rounded, 'Requested', fmtDateTime(a.createdAt)),
                if (a.isResolved)
                  InfoRow(Icons.how_to_reg_rounded, 'Reviewed',
                      '${fmtDateTime(a.reviewedAt)}${a.reviewerName == null ? '' : ' · ${a.reviewerName}'}'),
                if (a.note != null)
                  InfoRow(Icons.sticky_note_2_outlined, 'Note', a.note, color: a.status == 'rejected' ? cs.error : null),
                if (!a.isLatest)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('This is an older request. Only the latest request of this ${a.entityType} can be changed.',
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
            margin: EdgeInsets.zero,
            child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 8), child: Column(children: rows))),
        const SizedBox(height: 16),
        if (a.isPending)
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style:
                    OutlinedButton.styleFrom(foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
                onPressed: () => _run(widget.onReject, a),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Reject'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _run(widget.onApprove, a),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Approve'),
              ),
            ),
          ])
        else ...[
          if (a.isLatest)
            OutlinedButton.icon(
              onPressed: () => _run(widget.onReopen, a),
              icon: const Icon(Icons.restart_alt_rounded, size: 18),
              label: const Text('Reopen (set to pending)'),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: cs.error),
            onPressed: () => _run(widget.onDelete, a),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete record'),
          ),
        ],
        if (p != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              final nav = Navigator.of(context);
              nav.pop(true);
              await nav.push(MaterialPageRoute(builder: (_) => PlacementDetailScreen(id: p.id)));
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Open placement'),
          ),
        ],
      ],
    );
  }
}
