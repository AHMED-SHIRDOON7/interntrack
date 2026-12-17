import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'internship_detail_screen.dart';
import 'student_shell.dart';
import '../../services/data_sync.dart';

/// "Applications": status tabs, timeline, interview card, withdraw.
class ApplicationsTab extends StatefulWidget {
  const ApplicationsTab({super.key});

  @override
  State<ApplicationsTab> createState() => _ApplicationsTabState();
}

class _ApplicationsTabState extends State<ApplicationsTab> with AutoRefresh {
  late Future<List<Application>> _future = Repo.myApplications();

  static const _tabs = <(String, List<String>?)>[
    ('All', null),
    ('Pending', ['pending']),
    ('Shortlisted', ['shortlisted']),
    ('Interview', ['interview']),
    ('Selected', ['selected']),
    ('Closed', ['rejected', 'withdrawn']),
  ];

  @override
  Future<void> reloadData() async {
    final f = Repo.myApplications();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
    if (mounted) AppShell.of(context)?.refreshBadge();
  }

  Future<void> _withdraw(Application a) async {
    final ok = await confirm(
      context,
      'Withdraw application?',
      'Are you sure you want to withdraw your application for "${a.internshipTitle}"? You can apply again later while it is still open.',
      destructive: true,
      confirmLabel: 'Withdraw',
      icon: Icons.undo_rounded,
    );
    if (!ok || !mounted) return;
    if (await runAction(context, () => Repo.withdraw(a.id))) refresh();
  }

  Future<void> _openInternship(Application a) async {
    final i = Internship(
      id: a.internshipId,
      companyId: 0,
      categoryId: 0,
      title: a.internshipTitle,
      companyName: a.companyName,
      categoryIcon: a.categoryIcon,
      categoryColor: a.categoryColor,
      categoryName: a.categoryName,
      location: a.location ?? '',
      workType: a.workType ?? 'onsite',
    );
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => InternshipDetailScreen(initial: i, heroTag: 'app-internship-${a.id}')),
    );
    if (changed == true) refresh();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: Column(
        children: [
          TabBar(isScrollable: true, tabs: [for (final t in _tabs) Tab(text: t.$1)]),
          Expanded(
            child: FutureBuilder<List<Application>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const ListSkeleton();
                if (snap.hasError) return ErrorState(message: '${snap.error}', onRetry: refresh);
                final all = snap.data!;
                return TabBarView(
                  children: [
                    for (final t in _tabs) _list(t.$2 == null ? all : all.where((a) => t.$2!.contains(a.status)).toList(), t.$1),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<Application> list, String tab) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: list.isEmpty
          ? EmptyState(
              icon: Icons.assignment_outlined,
              title: tab == 'All' ? 'No applications yet' : 'Nothing here',
              message: tab == 'All' ? 'Find an internship that suits you and apply.' : 'No applications with this status.',
              action: tab == 'All'
                  ? FilledButton.icon(
                      onPressed: () => AppShell.of(context)?.goTo(StudentTabs.explore),
                      icon: const Icon(Icons.explore_rounded),
                      label: const Text('Browse internships'),
                    )
                  : null,
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              itemBuilder: (_, i) => ApplicationCard(
                app: list[i],
                onOpen: () => _openInternship(list[i]),
                onWithdraw: () => _withdraw(list[i]),
                onGoInternship: () => AppShell.of(context)?.goTo(StudentTabs.myInternship),
              ).staggered(i),
            ),
    );
  }
}

/// One application of the student: internship, status chip, timeline, interview card, withdraw.
class ApplicationCard extends StatelessWidget {
  final Application app;
  final VoidCallback? onOpen;
  final VoidCallback onWithdraw;
  final VoidCallback onGoInternship;
  const ApplicationCard(
      {super.key, required this.app, required this.onOpen, required this.onWithdraw, required this.onGoInternship});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = app;
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CategoryIconBox(icon: a.categoryIcon, color: a.categoryColor, heroTag: 'app-internship-${a.id}', size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.internshipTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                          Text(a.companyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusChip(a.status, small: true),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 12, runSpacing: 4, children: [
                  IconText(Icons.send_outlined, 'Applied ${fmtDate(a.appliedAt)}'),
                  if (a.location != null) IconText(Icons.place_outlined, a.location!),
                ]),
                const SizedBox(height: 12),
                _Timeline(status: a.status),
                if (a.status == 'interview' && a.interviewDate != null) ...[
                  const SizedBox(height: 12),
                  InterviewCard(app: a),
                ],
                if (a.status == 'selected') ...[
                  const SizedBox(height: 12),
                  NoticeCard(
                    icon: a.placementStatus == 'ongoing' ? Icons.celebration_rounded : Icons.pending_actions_rounded,
                    title: switch (a.placementStatus) {
                      'ongoing' => 'Your internship is ongoing',
                      'completed' => 'Internship completed',
                      'rejected' => 'Not approved by the coordinator',
                      _ => 'Congratulations! You were selected',
                    },
                    message: a.placementStatus == 'pending_approval'
                        ? 'The placement is awaiting coordinator approval.'
                        : 'Open "My Internship" to see the details.',
                    onTap: onGoInternship,
                  ),
                ],
                if (a.status == 'rejected' && a.companyNote != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(14)),
                    child: Text('Company note: ${a.companyNote}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                  ),
                ],
                if (a.canWithdraw) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: cs.error),
                      onPressed: onWithdraw,
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: const Text('Withdraw application'),
                    ),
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

/// Interview details (date/time, location or online link, note).
class InterviewCard extends StatelessWidget {
  final Application app;
  const InterviewCard({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    final loc = app.interviewLocation ?? '-';
    final online = loc.toLowerCase().contains('online') || loc.contains('http') || loc.contains('meet.');
    final d = DateTime.tryParse(app.interviewDate ?? '');
    final daysTo = d == null ? null : DateTime(d.year, d.month, d.day).difference(DateUtils.dateOnly(DateTime.now())).inDays;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s + 2),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // interview = needs attention → amber date tile
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(AppRadius.input)),
            child: Column(
              children: [
                Text(d == null ? '-' : '${d.day}',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: cs.onSecondaryContainer, height: 1.1)),
                Text(d == null ? '' : const ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'][d.month - 1],
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cs.onSecondaryContainer)),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  daysTo == null ? 'Interview' : (daysTo == 0 ? 'Interview · Today!' : 'Interview · in $daysTo ${daysTo == 1 ? 'day' : 'days'}'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                _line(context, Icons.schedule_rounded, fmtDateTime(app.interviewDate)),
                _line(context, online ? Icons.videocam_rounded : Icons.place_rounded, loc),
                if (app.interviewNote != null) _line(context, Icons.sticky_note_2_outlined, app.interviewNote!),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
    final c = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: c),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: TextStyle(color: c, fontSize: 12.5))),
        ],
      ),
    );
  }
}

/// pending → shortlisted → interview → selected (rejected/withdrawn shown as stopped).
class _Timeline extends StatelessWidget {
  final String status;
  const _Timeline({required this.status});

  static const _steps = ['pending', 'shortlisted', 'interview', 'selected'];
  static const _labels = ['Submitted', 'Shortlisted', 'Interview', 'Selected'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stopped = status == 'rejected' || status == 'withdrawn';
    final reached = stopped ? 0 : _steps.indexOf(status);
    final stopColor = status == 'rejected' ? cs.error : cs.onSurfaceVariant;
    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: i == 0
                          ? const SizedBox()
                          : Container(height: 2, color: !stopped && i <= reached ? cs.primary : cs.outlineVariant),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: stopped
                            ? (i == 0 ? stopColor : cs.surface)
                            : (i <= reached ? cs.primary : cs.surface),
                        border: Border.all(
                          color: stopped ? (i == 0 ? stopColor : cs.outline) : (i <= reached ? cs.primary : cs.outline),
                          width: 2,
                        ),
                      ),
                      child: (stopped && i == 0)
                          ? Icon(status == 'rejected' ? Icons.close_rounded : Icons.undo_rounded, size: 12, color: cs.surface)
                          : (!stopped && i <= reached)
                              ? Icon(Icons.check_rounded, size: 12, color: cs.onPrimary)
                              : null,
                    ),
                    Expanded(
                      child: i == _steps.length - 1
                          ? const SizedBox()
                          : Container(height: 2, color: !stopped && i < reached ? cs.primary : cs.outlineVariant),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  stopped && i == 0 ? statusLabel(status) : _labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: (!stopped && i <= reached) ? cs.primary : (stopped && i == 0 ? stopColor : cs.onSurfaceVariant),
                    fontWeight: (!stopped && i == reached) ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// "View application" (student): one application, opened from the internship detail bar.
class StudentApplicationScreen extends StatefulWidget {
  final int id;
  const StudentApplicationScreen({super.key, required this.id});

  @override
  State<StudentApplicationScreen> createState() => _StudentApplicationScreenState();
}

class _StudentApplicationScreenState extends State<StudentApplicationScreen> with AutoRefresh {
  late Future<Application> _future = Repo.application(widget.id);

  @override
  Future<void> reloadData() async {
    final f = Repo.application(widget.id);
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _withdraw(Application a) async {
    final ok = await confirm(
      context,
      'Withdraw application?',
      'Are you sure you want to withdraw your application for "${a.internshipTitle}"? You can apply again later while it is still open.',
      destructive: true,
      confirmLabel: 'Withdraw',
      icon: Icons.undo_rounded,
    );
    if (!ok || !mounted) return;
    if (await runAction(context, () => Repo.withdraw(a.id))) refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My application')),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<Application>(
          future: _future,
          onRetry: refresh,
          loading: const DetailSkeleton(),
          builder: (a) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ApplicationCard(
                app: a,
                onOpen: null, // opened from the internship page: back = internship
                onWithdraw: () => _withdraw(a),
                onGoInternship: () => Navigator.of(context).popUntil((r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
