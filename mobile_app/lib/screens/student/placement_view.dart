import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/certificate_pdf.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import 'report_form_screen.dart';

/// Student view of one placement: progress hero, details, weekly reports,
/// evaluation and certificate. [placement] must come from GET /placements/{id}.
class PlacementView extends StatelessWidget {
  final Placement placement;
  final VoidCallback onChanged;
  const PlacementView({super.key, required this.placement, required this.onChanged});

  Future<void> _openForm(BuildContext context, {ProgressReport? report}) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ReportFormScreen(placement: placement, report: report)),
    );
    if (ok == true) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final p = placement;
    final cs = Theme.of(context).colorScheme;

    if (p.status == 'pending_approval') return _PendingCard(p: p);

    final submitted = p.reports.where((r) => r.status == 'submitted').length;
    final revision = p.reports.where((r) => r.status == 'needs_revision').length;
    final canReport = p.isOngoing && p.freeWeeks.isNotEmpty;
    final start = parseDate(p.startDate);
    final week = start == null ? null : (DateTime.now().difference(start).inDays ~/ 7 + 1).clamp(1, p.durationWeeks);

    final children = <Widget>[
      // ---------- progress hero ----------
      HeaderCard(
        subtitle: p.companyName,
        title: p.internshipTitle,
        lines: [
          if (p.isOngoing && week != null) 'Week $week of ${p.durationWeeks}',
          '${fmtDate(p.startDate)}  →  ${fmtDate(p.endDate)}',
        ],
        trailing: ProgressRing(percent: p.progressPercent, size: 84, stroke: 8, onGradient: true, caption: 'progress'),
        bottom: Wrap(spacing: 6, runSpacing: 6, children: [
          Pill(statusLabel(p.status), icon: statusIcon(p.status), onGradient: true),
          Pill('${p.approvedReports}/${p.durationWeeks} approved', icon: Icons.verified_rounded, onGradient: true),
        ]),
      ),
      if (p.inactive && p.isOngoing)
        NoticeCard(
          secondary: true,
          icon: Icons.notification_important_rounded,
          title: 'No report submitted for ${p.daysSinceLastReport} days',
          message: 'The coordinator monitors placements with no report for 7+ days. Please submit this week\'s report.',
          onTap: canReport ? () => _openForm(context) : null,
        ),
      // ---------- stats ----------
      Row(children: [
        Expanded(child: _MiniStat(value: p.approvedReports, label: 'Approved', icon: Icons.verified_rounded, color: cs.primary)),
        const SizedBox(width: 10),
        Expanded(child: _MiniStat(value: submitted, label: 'Pending', icon: Icons.upload_rounded, color: cs.secondary)),
        const SizedBox(width: 10),
        Expanded(child: _MiniStat(value: revision, label: 'Revision', icon: Icons.edit_note_rounded, color: cs.secondary)),
      ]),
      const SizedBox(height: 12),
      // ---------- details ----------
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(children: [
            InfoRow(Icons.business_rounded, 'Company', p.companyName),
            InfoRow(Icons.supervisor_account_rounded, 'Workplace supervisor', p.workplaceSupervisor ?? 'Not assigned yet'),
            InfoRow(Icons.event_rounded, 'Duration', '${fmtDate(p.startDate)} – ${fmtDate(p.endDate)} (${p.durationWeeks} weeks)'),
            if (p.coordinatorNote != null) InfoRow(Icons.chat_outlined, 'Coordinator note', p.coordinatorNote),
          ]),
        ),
      ),
      // ---------- weekly reports ----------
      SectionHeader(
        'Weekly reports',
        icon: Icons.event_note_rounded,
        actionLabel: 'New',
        onAction: canReport ? () => _openForm(context) : null,
      ),
      if (p.reports.isEmpty)
        EmptyState(
          inline: true,
          icon: Icons.edit_calendar_outlined,
          message: p.isOngoing ? 'No reports submitted yet. Start with Week 1.' : 'No reports submitted.',
          action: canReport
              ? FilledButton.icon(onPressed: () => _openForm(context), icon: const Icon(Icons.add_rounded), label: const Text('New report'))
              : null,
        )
      else
        for (var i = 0; i < p.reports.length; i++)
          ReportTile(
            r: p.reports[i],
            onTap: () => showReport(context, p.reports[i]),
          ).staggered(i),
      if (canReport && p.reports.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: OutlinedButton.icon(
            onPressed: () => _openForm(context),
            icon: const Icon(Icons.add_rounded),
            label: Text('Submit Week ${p.freeWeeks.first}'),
          ),
        ),
      // ---------- evaluation ----------
      const SectionHeader('Company evaluation', icon: Icons.star_rate_rounded),
      if (p.evaluation == null)
        Card(
          child: ListTile(
            leading: Icon(Icons.hourglass_empty_rounded, color: cs.onSurfaceVariant),
            title: const Text('Not evaluated yet'),
            subtitle: const Text('The company will rate you on 5 criteria (1–5).'),
          ),
        )
      else
        EvaluationCard(evaluation: p.evaluation!),
      // ---------- certificate ----------
      const SectionHeader('Certificate', icon: Icons.workspace_premium_rounded),
      _CertificateCard(p: p),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  void showReport(BuildContext context, ProgressReport r) {
    final cs = Theme.of(context).colorScheme;
    showAppSheet(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: 'Week ${r.weekNo}',
            subtitle: '${fmtDate(r.reportDate)} · ${r.hours} hours',
            icon: Icons.event_note_rounded,
          ),
          Align(alignment: Alignment.centerLeft, child: StatusChip(r.status)),
          const SizedBox(height: 12),
          _block(context, 'Tasks completed', r.tasks),
          if (r.skillsLearned != null) _block(context, 'Skills learned', r.skillsLearned!),
          if (r.challenges != null) _block(context, 'Challenges', r.challenges!),
          if (r.companyComment != null) _comment(context, 'Company comment', r.companyComment!, cs.onSurfaceVariant),
          if (r.coordinatorComment != null) _comment(context, 'Coordinator comment', r.coordinatorComment!, cs.primary),
          const SizedBox(height: 8),
          if (r.canEdit && placement.isOngoing)
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openForm(context, report: r);
              },
              icon: const Icon(Icons.edit_rounded),
              label: Text(r.status == 'needs_revision' ? 'Revise and resubmit' : 'Edit'),
            )
          else if (r.status == 'approved')
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_rounded, size: 16, color: cs.onSurfaceVariant),
                const SizedBox(width: 6),
                Text('Approved — can no longer be edited', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _block(BuildContext context, String title, String text) => Padding(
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

  Widget _comment(BuildContext context, String title, String text, Color accent) => Container(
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
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 2),
            Text(text),
          ],
        ),
      );
}

class _PendingCard extends StatelessWidget {
  final Placement p;
  const _PendingCard({required this.p});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        HeaderCard(
          subtitle: 'Congratulations! You were selected',
          title: p.internshipTitle,
          lines: [p.companyName, 'Starts: ${fmtDate(p.startDate)}'],
          trailing: const Icon(Icons.celebration_rounded, color: AppColors.white, size: 44)
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.04, end: 0.04, duration: 700.ms),
        ),
        NoticeCard(
          secondary: true,
          icon: Icons.pending_actions_rounded,
          title: 'Awaiting coordinator approval',
          message: '${p.companyName} selected you. Once the coordinator approves, your internship will start '
              'and you will submit your weekly reports here.',
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  final int value;
  final String label;
  final IconData icon;
  final Color color;
  const _MiniStat({required this.value, required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          AnimatedCounter(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Weekly report row (week badge, date, hours, status, tasks preview).
class ReportTile extends StatelessWidget {
  final ProgressReport r;
  final VoidCallback onTap;
  const ReportTile({super.key, required this.r, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = statusColor(context, r.status);
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('WEEK', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 8.5, color: color, fontWeight: FontWeight.w700)),
                      Text('${r.weekNo}',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontSize: 17, color: color, fontWeight: FontWeight.w700, height: 1.1)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${fmtDate(r.reportDate)} · ${r.hours}h',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                          ),
                          StatusChip(r.status, small: true),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(r.tasks, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.35)),
                      if (r.status == 'needs_revision' && r.companyComment != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.chat_bubble_outline_rounded, size: 14, color: cs.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(r.companyComment!,
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Evaluation: overall ring + 5 criteria bars + recommendation + comments.
class EvaluationCard extends StatelessWidget {
  final Evaluation evaluation;
  const EvaluationCard({super.key, required this.evaluation});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final e = evaluation;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProgressRing(percent: e.overallScore.round(), size: 78, stroke: 8, caption: 'overall'),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Overall score', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Pill(recommendationLabel(e.recommendation),
                          icon: e.recommendation == 'not_recommended' ? Icons.thumb_down_alt_outlined : Icons.thumb_up_alt_rounded,
                          color: e.recommendation == 'not_recommended' ? cs.error : cs.primary),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (final c in e.criteria.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(criterionLabel(c.key), style: const TextStyle(fontSize: 13))),
                        for (var s = 1; s <= 5; s++)
                          Icon(s <= c.value ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: cs.primary),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ProgressBar(c.value * 20, height: 6),
                  ],
                ),
              ),
            if (e.comments != null) ...[
              const Divider(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.format_quote_rounded, color: cs.primary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(e.comments!, style: TextStyle(fontStyle: FontStyle.italic, color: cs.onSurfaceVariant, height: 1.45))),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CertificateCard extends StatefulWidget {
  final Placement p;
  const _CertificateCard({required this.p});

  @override
  State<_CertificateCard> createState() => _CertificateCardState();
}

class _CertificateCardState extends State<_CertificateCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function(Placement) action) async {
    setState(() => _busy = true);
    try {
      await action(widget.p);
    } catch (e) {
      if (mounted) showMsg(context, 'Could not create the PDF: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = widget.p;
    if (!p.hasCertificate) {
      final (String title, String msg) = switch (p.status) {
        'completed' when p.evaluation == null => ('Awaiting evaluation', 'The certificate is issued after the company evaluates you.'),
        'completed' => ('Awaiting the coordinator', 'The coordinator will issue your certificate soon.'),
        'terminated' || 'rejected' => ('No certificate', 'This placement was not completed.'),
        _ => ('Not ready yet', 'The certificate is issued once the internship is completed and evaluated.'),
      };
      return Card(
        child: ListTile(
          leading: Icon(Icons.lock_clock_rounded, color: cs.onSurfaceVariant),
          title: Text(title),
          subtitle: Text(msg),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              IconBadge(Icons.workspace_premium_rounded, color: cs.primary, size: 48),
              const SizedBox(width: AppSpace.s),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Completion certificate', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                  Text(p.certificateNo!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text('Issued ${fmtDate(p.certificateDate)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                ]),
              ),
              const StatusChip('completed', small: true),
            ]),
            const SizedBox(height: AppSpace.s),
            if (_busy)
              const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)))
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _run(CertificatePdf.download),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Download'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _run(CertificatePdf.share),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Share'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
