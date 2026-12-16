import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';
import 'applicants_tab.dart';
import 'vacancy_actions.dart';
import '../../services/data_sync.dart';

/// Company vacancy detail: cover / category header, pipeline counts, details and
/// visible actions (Edit, Close / Reopen, Delete, View applicants).
class VacancyDetailScreen extends StatefulWidget {
  final Internship initial;
  const VacancyDetailScreen({super.key, required this.initial});

  @override
  State<VacancyDetailScreen> createState() => _VacancyDetailScreenState();
}

class _VacancyDetailScreenState extends State<VacancyDetailScreen> with AutoRefresh {
  late Internship _i = widget.initial;
  List<Application> _apps = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    reloadData();
  }

  @override
  Future<void> reloadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await Future.wait([Repo.internship(_i.id), Repo.companyApplications(internshipId: _i.id)]);
      if (!mounted) return;
      setState(() {
        _i = r[0] as Internship;
        _apps = r[1] as List<Application>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _applicants([String? status]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ApplicantsScreen(internship: _i, initialStatus: status)));
    refresh();
  }

  Future<void> _onAction(VacancyAction a) async {
    switch (a) {
      case VacancyAction.view:
        return;
      case VacancyAction.applicants:
        return _applicants();
      case VacancyAction.edit:
        if (await VacancyActions.edit(context, _i)) refresh();
      case VacancyAction.toggle:
        if (await VacancyActions.toggle(context, _i)) refresh();
      case VacancyAction.delete:
        if (await VacancyActions.delete(context, _i) && mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = categoryColor(_i.categoryColor);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.4), c);
    final st = VacancyActions.statusOf(_i);
    int count(String s) => _apps.where((a) => a.status == s).length;
    final pipeline = [
      ('pending', 'New', Icons.fiber_new_rounded),
      ('shortlisted', 'Shortlisted', Icons.star_rounded),
      ('interview', 'Interview', Icons.event_available_rounded),
      ('selected', 'Selected', Icons.emoji_events_rounded),
      ('rejected', 'Rejected', Icons.cancel_rounded),
    ];

    final body = <Widget>[
      Text(_i.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.25)),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        Pill(_i.categoryName, color: c, icon: categoryIcon(_i.categoryIcon)),
        StatusChip(st, small: true),
        if (_i.isFeatured) const Pill('Featured', icon: Icons.star_rounded),
      ]),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: NoticeCard(icon: Icons.cloud_off_rounded, title: 'Could not refresh the data', message: _error, onTap: refresh),
        ),
      if (st == 'expired')
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: NoticeCard(
            secondary: true,
            icon: Icons.event_busy_rounded,
            title: 'The deadline has passed',
            message: 'Students can no longer apply. Edit the deadline to accept new applications.',
          ),
        ),
      const SizedBox(height: 14),
      // ---------- action buttons ----------
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => _onAction(VacancyAction.edit),
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: const Text('Edit'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _onAction(VacancyAction.toggle),
            icon: Icon(_i.isOpen ? Icons.lock_outline_rounded : Icons.lock_open_rounded, size: 18),
            label: Text(_i.isOpen ? 'Close' : 'Reopen'),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          tooltip: 'Delete vacancy',
          style: IconButton.styleFrom(foregroundColor: cs.error, side: BorderSide(color: cs.error.withValues(alpha: 0.6))),
          onPressed: () => _onAction(VacancyAction.delete),
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ]),
      // ---------- pipeline ----------
      SectionHeader('Applicants (${_apps.where((a) => a.status != 'withdrawn').length})',
          icon: Icons.people_alt_rounded, actionLabel: 'View all', onAction: () => _applicants()),
      SizedBox(
        height: 112,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: pipeline.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, k) {
            final (s, label, icon) = pipeline[k];
            final n = count(s);
            return SizedBox(
              width: 104,
              child: Card(
                margin: EdgeInsets.zero,
                child: InkWell(
                  onTap: () => _applicants(s),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(icon, size: 20, color: statusColor(context, s)),
                      const Spacer(),
                      AnimatedCounter(n, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 8),
      // ---------- details ----------
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(children: [
            InfoRow(Icons.place_outlined, 'Location', _i.location),
            InfoRow(workTypeIcon(_i.workType), 'Work type', workTypeLabel(_i.workType)),
            InfoRow(Icons.event_seat_outlined, 'Slots', '${_i.remainingSlots} of ${_i.slots} left'),
            InfoRow(Icons.timelapse_rounded, 'Duration', '${_i.durationWeeks} weeks'),
            InfoRow(Icons.event_busy_outlined, 'Deadline', '${fmtDate(_i.deadline)} · ${deadlineText(_i.daysLeft)}'),
            InfoRow(Icons.play_circle_outline_rounded, 'Start date', _i.startDate == null ? 'Flexible' : fmtDate(_i.startDate)),
            InfoRow(Icons.schedule_rounded, 'Posted', fmtDate(_i.createdAt)),
          ]),
        ),
      ),
      const SectionHeader('Description', icon: Icons.notes_rounded),
      Text(_i.description, style: TextStyle(height: 1.5, color: cs.onSurfaceVariant)),
      if (_i.requirements != null && _i.requirements!.isNotEmpty) ...[
        const SectionHeader('Requirements', icon: Icons.checklist_rounded),
        Text(_i.requirements!, style: TextStyle(height: 1.5, color: cs.onSurfaceVariant)),
      ],
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, true);
      },
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: refresh,
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 190,
                backgroundColor: dark,
                foregroundColor: Colors.white,
                leading: BackButton(onPressed: () => Navigator.pop(context, true)),
                actions: [
                  PopupMenuButton<VacancyAction>(
                    tooltip: 'Vacancy actions',
                    onSelected: _onAction,
                    itemBuilder: (ctx) => VacancyActions.menu(ctx, _i, withView: false),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(fit: StackFit.expand, children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, dark]),
                      ),
                      child: Align(
                        alignment: const Alignment(0.9, 0.2),
                        child: Icon(categoryIcon(_i.categoryIcon), size: 150, color: Colors.white.withValues(alpha: 0.12)),
                      ),
                    ),
                    if (_i.coverImage != null) ...[
                      AppImage(_i.coverImage, fallback: const SizedBox.shrink()),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [dark.withValues(alpha: 0.45), dark.withValues(alpha: 0.2), dark.withValues(alpha: 0.6)],
                          ),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
              if (_loading) const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverList.list(children: [for (var k = 0; k < body.length; k++) body[k].staggered(k)]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
