import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/approval_widgets.dart';
import '../../utils/open_file.dart';
import '../../widgets/common.dart';
import '../../widgets/evaluation_sheet.dart';
import '../../widgets/media.dart';
import '../../widgets/placement_widgets.dart';
import '../profiles/company_profile_screen.dart';
import '../profiles/student_profile_screen.dart';
import '../student/placement_view.dart' show EvaluationCard, ReportTile;
import '../../services/data_sync.dart';

/// Placement detail for the coordinator and the company (SPEC section 7):
/// approval (approve / reject / reopen), dates & workplace supervisor, complete / terminate,
/// certificate, delete (rejected only), weekly reports with comments/review and the evaluation.
/// Pops with true when the placement was deleted.
class PlacementDetailScreen extends StatefulWidget {
  final int id;

  /// Opens the report of this week once the placement is loaded (from a notification).
  final int? openWeek;
  const PlacementDetailScreen({super.key, required this.id, this.openWeek});

  @override
  State<PlacementDetailScreen> createState() => _PlacementDetailScreenState();
}

class _PlacementDetailScreenState extends State<PlacementDetailScreen> with AutoRefresh {
  late Future<Placement> _future = Repo.placement(widget.id);
  bool _busy = false;
  bool _weekOpened = false;

  void _openWeek(Placement p, String role) {
    if (_weekOpened || widget.openWeek == null) return;
    _weekOpened = true;
    final r = p.reports.where((x) => x.weekNo == widget.openWeek).firstOrNull;
    if (r == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openReport(p, r, role);
    });
  }

  @override
  Future<void> reloadData() async {
    final f = Repo.placement(widget.id);
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  /// Runs an action with a snackbar, then reloads.
  Future<bool> _act(Future<String> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final ok = await runAction(context, action);
    if (mounted) setState(() => _busy = false);
    if (ok && mounted) await refresh();
    return ok;
  }

  // ---------------- coordinator ----------------
  Future<void> _approve(Placement p) async {
    final note = await askNote(
      context,
      title: 'Approve placement?',
      message:
          '${p.studentName} will start "${p.internshipTitle}" at ${p.companyName}. Their other open applications will be withdrawn.',
      confirmLabel: 'Approve',
      required: false,
      hint: 'Optional message for the student and company',
      icon: Icons.verified_rounded,
    );
    if (note == null) return;
    await _act(() => Repo.approvePlacement(p.id, note: note.isEmpty ? null : note));
  }

  Future<void> _reject(Placement p) async {
    final note = await askNote(
      context,
      title: 'Reject placement?',
      message: 'The application of ${p.studentName} will be marked as rejected. The student and the company will see your note.',
      confirmLabel: 'Reject',
      destructive: true,
      icon: Icons.cancel_outlined,
    );
    if (note == null) return;
    await _act(() => Repo.rejectPlacement(p.id, note));
  }

  Future<void> _reopen(Placement p) async {
    if (p.approvalId == null) return;
    final ok = await confirm(
        context, 'Reopen placement?', 'The placement goes back to "Pending approval" and the application to "Selected".',
        confirmLabel: 'Reopen', icon: Icons.restart_alt_rounded);
    if (ok) await _act(() => Repo.decideApproval(p.approvalId!, 'pending'));
  }

  Future<void> _delete(Placement p) async {
    final ok = await confirm(
        context, 'Delete placement?', 'This rejected placement and its approval history will be removed permanently.',
        destructive: true, confirmLabel: 'Delete', icon: Icons.delete_forever_rounded);
    if (!ok || !mounted) return;
    final done = await runAction(context, () => Repo.deletePlacement(p.id));
    if (done && mounted) Navigator.pop(context, true);
  }

  Future<void> _certificate(Placement p) async {
    final ok = await confirm(context, 'Issue certificate?',
        'A certificate number will be generated for ${p.studentName}. The student can then download it.',
        confirmLabel: 'Issue', icon: Icons.workspace_premium_rounded);
    if (ok) await _act(() => Repo.issueCertificate(p.id));
  }

  // ---------------- company + coordinator ----------------
  Future<void> _setStatus(Placement p, String status) async {
    final completed = status == 'completed';
    final ok = await confirm(
      context,
      completed ? 'Mark as completed?' : 'Terminate placement?',
      completed
          ? 'The internship of ${p.studentName} ends today. Weekly reports will be closed.'
          : 'The internship of ${p.studentName} will be stopped and no certificate can be issued.',
      destructive: !completed,
      confirmLabel: completed ? 'Complete' : 'Terminate',
      icon: completed ? Icons.task_alt_rounded : Icons.stop_circle_outlined,
    );
    if (ok) await _act(() => Repo.setPlacementStatus(p.id, status));
  }

  Future<void> _evaluate(Placement p) async {
    final body = await showEvaluationSheet(context, p);
    if (body == null || !mounted) return;
    await _act(() => Repo.evaluate(p.id, body));
  }

  Future<void> _edit(Placement p) async {
    if (await showEditPlacementSheet(context, p)) refresh();
  }

  // ---------------- reports ----------------
  void _openReport(Placement p, ProgressReport r, String role) {
    showAppSheet(
      context,
      builder: (ctx) => _ReportSheet(
        r: r,
        role: role,
        canReview: role == 'company' && p.isOngoing && r.status == 'submitted',
        onComment: (text) async {
          Navigator.pop(ctx);
          await _act(() => Repo.commentProgressReport(r.id, text));
        },
        onReview: (status, comment) async {
          Navigator.pop(ctx);
          await _act(() => Repo.reviewProgressReport(r.id, status, comment: comment));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider>().user?.role ?? '';
    return FutureView<Placement>(
      future: _future,
      onRetry: refresh,
      scaffoldTitle: 'Placement',
      loading: const DetailSkeleton(),
      builder: (p) {
        _openWeek(p, role);
        return Scaffold(
        appBar: AppBar(
          title: const Text('Placement'),
          actions: [
            if (role == 'coordinator' && p.status == 'rejected')
              IconButton(
                tooltip: 'Delete placement',
                onPressed: _busy ? null : () => _delete(p),
                icon: Icon(Icons.delete_outline_rounded, color: Theme.of(context).colorScheme.error),
              ),
          ],
          bottom:
              _busy ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3)) : null,
        ),
        body: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: _sections(context, p, role).indexed.map((e) => e.$2.staggered(e.$1)).toList(),
          ),
        ),
      );
      },
    );
  }

  List<Widget> _sections(BuildContext context, Placement p, String role) {
    final cs = Theme.of(context).colorScheme;
    final coordinator = role == 'coordinator';
    final canEdit = coordinator || (role == 'company' && p.isEditableByCompany);
    final canEvaluate = role == 'company' && (p.isOngoing || p.status == 'completed');
    final s = p.student;
    return [
      // ---------- hero ----------
      HeaderCard(
        subtitle: p.companyName,
        title: p.internshipTitle,
        lines: [
          p.institution == null ? p.studentName : '${p.studentName} · ${p.institution}',
          '${fmtDate(p.startDate)}  →  ${fmtDate(p.endDate)}',
        ],
        trailing: ProgressRing(percent: p.progressPercent, size: 80, stroke: 8, onGradient: true, caption: 'progress'),
        bottom: Wrap(spacing: 6, runSpacing: 6, children: [
          Pill(statusLabel(p.status), icon: statusIcon(p.status), onGradient: true),
          Pill('${p.approvedReports}/${p.durationWeeks} reports approved', icon: Icons.verified_rounded, onGradient: true),
        ]),
      ),
      if (p.inactive)
        NoticeCard(
          secondary: true,
          icon: Icons.notification_important_rounded,
          title: 'No report for ${p.daysSinceLastReport} days',
          message: p.lastReportDate == null
              ? 'The student has not submitted any report yet.'
              : 'Last report: ${fmtDate(p.lastReportDate)}.',
        ),
      // ---------- approval ----------
      _ApprovalCard(
        p: p,
        coordinator: coordinator,
        busy: _busy,
        onApprove: () => _approve(p),
        onReject: () => _reject(p),
        onReopen: () => _reopen(p),
      ),
      // ---------- details ----------
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
          child: Column(children: [
            Row(children: [
              Icon(Icons.info_outline_rounded, size: 19, color: cs.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('Details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              if (canEdit)
                TextButton.icon(
                  onPressed: _busy ? null : () => _edit(p),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text('Edit'),
                ),
            ]),
            InkWell(
              onTap: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => StudentProfileScreen(studentId: p.studentId))),
              child: Row(children: [
                Expanded(child: InfoRow(Icons.person_outline_rounded, 'Student', p.studentName)),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ]),
            ),
            if (s?.email != null) InfoRow(Icons.alternate_email_rounded, 'Student email', s!.email),
            if (s?.phone != null) InfoRow(Icons.phone_outlined, 'Student phone', s!.phone),
            if (coordinator)
              InkWell(
                onTap: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => CompanyProfileScreen(companyId: p.companyId))),
                child: Row(children: [
                  Expanded(child: InfoRow(Icons.business_rounded, 'Company', p.companyName)),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                ]),
              )
            else
              InfoRow(Icons.business_rounded, 'Company', p.companyName),
            InfoRow(Icons.supervisor_account_rounded, 'Workplace supervisor', p.workplaceSupervisor ?? 'Not assigned yet'),
            InfoRow(Icons.play_circle_outline_rounded, 'Start date', fmtDate(p.startDate)),
            InfoRow(Icons.flag_outlined, 'End date', fmtDate(p.endDate)),
            InfoRow(Icons.timelapse_rounded, 'Planned duration', '${p.durationWeeks} weeks'),
            if (p.coordinatorNote != null) InfoRow(Icons.chat_outlined, 'Coordinator note', p.coordinatorNote),
            if (p.hasCertificate)
              InfoRow(Icons.workspace_premium_rounded, 'Certificate', '${p.certificateNo} · ${fmtDate(p.certificateDate)}'),
          ]),
        ),
      ),
      // ---------- actions ----------
      if (p.isOngoing || (coordinator && p.canIssueCertificate))
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (p.isOngoing)
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
                        onPressed: _busy ? null : () => _setStatus(p, 'terminated'),
                        icon: const Icon(Icons.stop_circle_outlined, size: 18),
                        label: const Text('Terminate'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : () => _setStatus(p, 'completed'),
                        icon: const Icon(Icons.task_alt_rounded, size: 18),
                        label: const Text('Complete'),
                      ),
                    ),
                  ]),
                if (coordinator && p.canIssueCertificate)
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _certificate(p),
                    icon: const Icon(Icons.workspace_premium_rounded),
                    label: const Text('Issue certificate'),
                  ),
              ],
            ),
          ),
        ),
      if (role == 'company' && p.status == 'completed' && !p.hasEvaluation)
        NoticeCard(
          secondary: true,
          icon: Icons.star_half_rounded,
          title: 'Please evaluate the intern',
          message: 'The coordinator can issue the certificate after your evaluation.',
          onTap: () => _evaluate(p),
        ),
      if (coordinator && p.status == 'completed' && !p.hasEvaluation)
        const NoticeCard(
          icon: Icons.hourglass_empty_rounded,
          title: 'Waiting for the company evaluation',
          message: 'The certificate can be issued after the company evaluates the student.',
        ),
      // ---------- weekly reports ----------
      SectionHeader('Weekly reports (${p.reports.length})', icon: Icons.event_note_rounded),
      if (p.reports.isEmpty)
        const EmptyState(inline: true, icon: Icons.edit_calendar_outlined, message: 'No reports submitted yet.')
      else
        for (final r in p.reports) ReportTile(r: r, onTap: () => _openReport(p, r, role)),
      // ---------- evaluation ----------
      SectionHeader(
        'Evaluation',
        icon: Icons.star_rate_rounded,
        actionLabel: canEvaluate && p.evaluation != null ? 'Edit' : null,
        onAction: canEvaluate && p.evaluation != null ? () => _evaluate(p) : null,
      ),
      if (p.evaluation == null)
        Card(
          child: ListTile(
            leading: Icon(Icons.hourglass_empty_rounded, color: cs.onSurfaceVariant),
            title: const Text('Not evaluated yet'),
            subtitle: Text(canEvaluate
                ? 'Rate the intern on 5 criteria (1–5). Needed before the certificate can be issued.'
                : 'The company rates the intern on 5 criteria (1–5).'),
          ),
        )
      else
        EvaluationCard(evaluation: p.evaluation!),
      if (canEvaluate)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: FilledButton.tonalIcon(
            onPressed: _busy ? null : () => _evaluate(p),
            icon: Icon(p.evaluation == null ? Icons.star_rate_rounded : Icons.edit_rounded),
            label: Text(p.evaluation == null ? 'Evaluate intern' : 'Update evaluation'),
          ),
        ),
    ];
  }
}

class _ApprovalCard extends StatelessWidget {
  final Placement p;
  final bool coordinator;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onReopen;
  const _ApprovalCard({
    required this.p,
    required this.coordinator,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onReopen,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = p.approvalStatus ?? (p.isPendingApproval ? 'pending' : (p.status == 'rejected' ? 'rejected' : 'approved'));
    final note = p.approvalNote ?? (p.status == 'rejected' ? p.coordinatorNote : null);
    final text = switch (status) {
      'pending' => coordinator
          ? 'The company selected this student. Approve to start the internship.'
          : 'Waiting for the coordinator to approve this placement.',
      'rejected' => 'The coordinator did not approve this placement.',
      _ => 'Approved by the coordinator.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.fact_check_outlined, size: 19, color: cs.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('Approval', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              StatusChip(status, small: true),
            ]),
            const SizedBox(height: 8),
            Text(text, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            if (note != null && status != 'pending') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (status == 'rejected' ? cs.error : cs.primary).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(note, style: const TextStyle(fontSize: 13)),
              ),
            ],
            if (coordinator && p.isPendingApproval) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
                    onPressed: busy ? null : onReject,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : onApprove,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                ),
              ]),
            ],
            if (coordinator && p.status == 'rejected' && p.approvalId != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: busy ? null : onReopen,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reopen for review'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Report content + coordinator comment / company review.
class _ReportSheet extends StatefulWidget {
  final ProgressReport r;
  final String role;
  final bool canReview;
  final ValueChanged<String> onComment;
  final void Function(String status, String? comment) onReview;
  const _ReportSheet(
      {required this.r, required this.role, required this.canReview, required this.onComment, required this.onReview});

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  late final _comment = TextEditingController(text: widget.role == 'coordinator' ? widget.r.coordinatorComment : null);
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Widget _block(String title, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(height: 1.45)),
          ],
        ),
      );

  Widget _quote(String title, String text, Color accent) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            const SizedBox(height: 2),
            Text(text),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = widget.r;
    final coordinator = widget.role == 'coordinator';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
            title: 'Week ${r.weekNo}', subtitle: '${fmtDate(r.reportDate)} · ${r.hours} hours', icon: Icons.event_note_rounded),
        Align(alignment: Alignment.centerLeft, child: StatusChip(r.status)),
        const SizedBox(height: 12),
        _block('Tasks completed', r.tasks),
        if (r.skillsLearned != null) _block('Skills learned', r.skillsLearned!),
        if (r.challenges != null) _block('Challenges', r.challenges!),
        if (r.attachment != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: r.attachmentIsPdf
                ? OutlinedButton.icon(
                    onPressed: () => openFileUrl(context, r.attachment, what: 'attachment'),
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: const Text('Open attachment (PDF)'),
                  )
                : GestureDetector(
                    onTap: () => showImageViewer(context, r.attachment!, title: 'Week ${r.weekNo} attachment'),
                    child: AppImage(r.attachment, height: 160, width: double.infinity, radius: BorderRadius.circular(14)),
                  ),
          ),
        if (r.companyComment != null) _quote('Company comment', r.companyComment!, cs.onSurfaceVariant),
        if (r.coordinatorComment != null && !coordinator) _quote('Coordinator comment', r.coordinatorComment!, cs.primary),
        if (coordinator || widget.canReview) ...[
          const SizedBox(height: 4),
          TextField(
            controller: _comment,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: coordinator ? 'Coordinator comment' : 'Comment for the student',
              hintText: coordinator ? 'Feedback visible to the student' : 'Required when asking for a revision',
              errorText: _error,
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (coordinator)
          FilledButton.icon(
            onPressed: () {
              final t = _comment.text.trim();
              if (t.isEmpty) return setState(() => _error = 'Write a comment first');
              widget.onComment(t);
            },
            icon: const Icon(Icons.send_rounded),
            label: Text(r.coordinatorComment == null ? 'Add comment' : 'Update comment'),
          ),
        if (widget.canReview)
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  final t = _comment.text.trim();
                  if (t.isEmpty) return setState(() => _error = 'Explain what needs to be revised');
                  widget.onReview('needs_revision', t);
                },
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Needs revision'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () {
                  final t = _comment.text.trim();
                  widget.onReview('approved', t.isEmpty ? null : t);
                },
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Approve'),
              ),
            ),
          ]),
      ],
    );
  }
}
