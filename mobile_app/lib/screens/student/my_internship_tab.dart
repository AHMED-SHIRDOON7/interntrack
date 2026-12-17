import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/approval_widgets.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'placement_view.dart';
import 'student_shell.dart';
import '../../services/data_sync.dart';
import '../../theme/app_theme.dart';

class _MyData {
  final Placement? current; // ongoing (with detail) or pending_approval
  final List<Placement> past;
  _MyData(this.current, this.past);
}

/// "My Internship": current placement (progress, weekly reports, evaluation)
/// + previous placements (certificate download).
class MyInternshipTab extends StatefulWidget {
  const MyInternshipTab({super.key});

  @override
  State<MyInternshipTab> createState() => _MyInternshipTabState();
}

class _MyInternshipTabState extends State<MyInternshipTab> with AutoRefresh {
  late Future<_MyData> _future = _load();

  Future<_MyData> _load() async {
    final all = await Repo.placements();
    final cur = all.where((p) => p.status == 'ongoing' || p.status == 'pending_approval').firstOrNull;
    final past = all.where((p) => p != cur).toList();
    return _MyData(cur == null ? null : await Repo.placement(cur.id), past);
  }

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
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: FutureView<_MyData>(
        future: _future,
        onRetry: refresh,
        loading: const DetailSkeleton(),
        builder: (d) {
          if (d.current == null && d.past.isEmpty) {
            return EmptyState(
              icon: Icons.work_off_outlined,
              title: 'No internship yet',
              message: 'Once a company selects you and the coordinator approves, your internship will appear here.',
              action: FilledButton.icon(
                onPressed: () => AppShell.of(context)?.goTo(StudentTabs.explore),
                icon: const Icon(Icons.explore_rounded),
                label: const Text('Browse internships'),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (d.current != null) PlacementView(placement: d.current!, onChanged: refresh),
              // placement approvals with the coordinator's notes (read-only); new key = fresh data on every reload
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: MyApprovalsCard(key: ObjectKey(d), placementsOnly: true),
              ),
              if (d.past.isNotEmpty) ...[
                const SectionHeader('Past internships', icon: Icons.history_rounded),
                for (var i = 0; i < d.past.length; i++)
                  _PastCard(
                    p: d.past[i],
                    onTap: () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => StudentPlacementScreen(id: d.past[i].id)));
                      refresh();
                    },
                  ).staggered(i),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PastCard extends StatelessWidget {
  final Placement p;
  final VoidCallback onTap;
  const _PastCard({required this.p, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CategoryIconBox(icon: p.categoryIcon, color: p.categoryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.internshipTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(p.companyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        StatusChip(p.status, small: true),
                        if (p.hasCertificate) Pill('Certificate', icon: Icons.workspace_premium_rounded, color: context.tokens.success),
                        if (p.overallScore != null) Pill('${p.overallScore!.toStringAsFixed(0)}%', icon: Icons.star_rounded),
                      ]),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen view of one placement (used for previous placements).
class StudentPlacementScreen extends StatefulWidget {
  final int id;

  /// Opens the report of this week once the placement is loaded (from a notification).
  final int? openWeek;
  const StudentPlacementScreen({super.key, required this.id, this.openWeek});

  @override
  State<StudentPlacementScreen> createState() => _StudentPlacementScreenState();
}

class _StudentPlacementScreenState extends State<StudentPlacementScreen> with AutoRefresh {
  late Future<Placement> _future = Repo.placement(widget.id);
  bool _weekOpened = false;

  void _openWeek(BuildContext context, Placement p) {
    if (_weekOpened || widget.openWeek == null) return;
    _weekOpened = true;
    final r = p.reports.where((x) => x.weekNo == widget.openWeek).firstOrNull;
    if (r == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PlacementView(placement: p, onChanged: refresh).showReport(context, r);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Internship')),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<Placement>(
          future: _future,
          onRetry: refresh,
          loading: const DetailSkeleton(),
          builder: (p) {
            _openWeek(context, p);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [PlacementView(placement: p, onChanged: refresh)],
            );
          },
        ),
      ),
    );
  }
}
