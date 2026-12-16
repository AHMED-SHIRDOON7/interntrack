import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import 'application_detail_screen.dart';
import '../../services/data_sync.dart';

/// Pipeline stages shown as tabs (withdrawn applications are hidden).
const applicantStages = [
  ('pending', 'New'),
  ('shortlisted', 'Shortlisted'),
  ('interview', 'Interview'),
  ('selected', 'Selected'),
  ('rejected', 'Rejected'),
];

/// Company "Applicants" tab (all vacancies, with a vacancy filter).
class ApplicantsTab extends StatelessWidget {
  const ApplicantsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Column(children: [
      if (user != null && user.isPending)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: PendingBanner(role: user.role, note: user.approvalStatus == 'rejected' ? user.approvalNote : null),
        ),
      const Expanded(child: ApplicantsView()),
    ]);
  }
}

/// Applicants of one vacancy (opened from the vacancy detail / ⋮ menu).
class ApplicantsScreen extends StatelessWidget {
  final Internship internship;
  final String? initialStatus;
  const ApplicantsScreen({super.key, required this.internship, this.initialStatus});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Applicants'),
          Text(internship.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
        ]),
      ),
      body: ApplicantsView(internshipId: internship.id, initialStatus: initialStatus),
    );
  }
}

/// Tabs New / Shortlisted / Interview / Selected / Rejected with live counts.
class ApplicantsView extends StatefulWidget {
  final int? internshipId;
  final String? initialStatus;
  const ApplicantsView({super.key, this.internshipId, this.initialStatus});

  @override
  State<ApplicantsView> createState() => _ApplicantsViewState();
}

class _ApplicantsViewState extends State<ApplicantsView> with SingleTickerProviderStateMixin, AutoRefresh {
  late final _tabs = TabController(
    length: applicantStages.length,
    vsync: this,
    initialIndex: applicantStages.indexWhere((s) => s.$1 == widget.initialStatus).clamp(0, applicantStages.length - 1),
  );
  late Future<List<Application>> _future = _fetch();

  /// Vacancy filter (only on the shell tab).
  int? _vacancyId;

  Future<List<Application>> _fetch() => Repo.companyApplications(internshipId: widget.internshipId);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Future<void> reloadData() async {
    final f = _fetch();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
    if (mounted) AppShell.of(context)?.refreshBadge();
  }

  Future<void> _open(Application a) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ApplicationDetailScreen(id: a.id, initial: a)));
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<List<Application>>(
      future: _future,
      builder: (context, snap) {
        final all = (snap.data ?? const <Application>[]).where((a) => a.status != 'withdrawn').toList();
        // vacancy choices from the loaded applications
        final vacancies = <int, String>{for (final a in all) a.internshipId: a.internshipTitle};
        final list = _vacancyId == null ? all : all.where((a) => a.internshipId == _vacancyId).toList();
        int count(String s) => list.where((a) => a.status == s).length;

        Widget page(String status) {
          if (snap.connectionState != ConnectionState.done) return const ListSkeleton();
          if (snap.hasError) return ErrorState(message: '${snap.error}', onRetry: refresh);
          final items = list.where((a) => a.status == status).toList();
          return RefreshIndicator(
            onRefresh: refresh,
            child: items.isEmpty
                ? EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No ${statusLabel(status).toLowerCase()} applicants',
                    message: switch (status) {
                      'pending' => all.isEmpty
                          ? 'When students apply to your vacancies they appear here.'
                          : 'New applications will appear here.',
                      'shortlisted' => 'Shortlist promising applicants from the "New" tab.',
                      'interview' => 'Schedule an interview with a shortlisted applicant.',
                      'selected' => 'Selected applicants become interns after coordinator approval.',
                      _ => 'Rejected applications will appear here.',
                    },
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: items.length,
                    itemBuilder: (_, i) => ApplicantCard(a: items[i], onTap: () => _open(items[i])).staggered(i),
                  ),
          );
        }

        return Column(children: [
          if (widget.internshipId == null && vacancies.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: DropdownButtonFormField<int?>(
                initialValue: _vacancyId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Vacancy',
                  prefixIcon: Icon(Icons.work_outline_rounded),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('All vacancies')),
                  for (final e in vacancies.entries)
                    DropdownMenuItem<int?>(value: e.key, child: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _vacancyId = v),
              ),
            ),
          TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final (s, label) in applicantStages)
                Tab(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(label),
                    const SizedBox(width: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Container(
                        key: ValueKey(count(s)),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: s == 'pending' && count(s) > 0 ? cs.secondary : cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('${count(s)}',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: s == 'pending' && count(s) > 0 ? cs.onSecondary : cs.onSurfaceVariant)),
                      ),
                    ),
                  ]),
                ),
            ],
          ),
          Expanded(
            child: TabBarView(controller: _tabs, children: [for (final (s, _) in applicantStages) page(s)]),
          ),
        ]);
      },
    );
  }
}

/// Applicant row: photo, name, institution, vacancy, GPA, CV, applied / interview time.
class ApplicantCard extends StatelessWidget {
  final Application a;
  final VoidCallback onTap;
  const ApplicantCard({super.key, required this.a, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = a.studentName ?? 'Student';
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppAvatar(name: name, photo: a.studentPhoto, size: AvatarSize.m),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                    Text(timeAgo(a.appliedAt), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ]),
                  if (a.studentInstitution != null || a.studentDepartment != null)
                    Text([a.studentDepartment, a.studentInstitution].whereType<String>().join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  IconText(Icons.work_outline_rounded, a.internshipTitle),
                  if (a.status == 'interview' && a.interviewDate != null)
                    IconText(Icons.event_available_rounded, '${fmtDateTime(a.interviewDate)} · ${a.interviewLocation ?? ''}',
                        color: cs.secondary),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    StatusChip(a.status, small: true),
                    if (a.studentGpa != null) Pill('GPA ${a.studentGpa!.toStringAsFixed(2)}', icon: Icons.grade_outlined),
                    if (a.attachCv) const Pill('CV attached', icon: Icons.picture_as_pdf_outlined),
                    if (a.placementStatus != null) StatusChip(a.placementStatus!, small: true),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
