import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';
import '../profiles/company_profile_screen.dart';
import 'applications_tab.dart';
import 'apply_sheet.dart';
import '../../services/data_sync.dart';

/// Internship detail: Hero header in the category colour, company card, info chips,
/// description, requirements, sticky Save + Apply bar.
/// Pops with `true` when something changed (saved / applied) so lists can refresh.
class InternshipDetailScreen extends StatefulWidget {
  final Internship initial;
  final String heroTag;
  const InternshipDetailScreen({super.key, required this.initial, required this.heroTag});

  @override
  State<InternshipDetailScreen> createState() => _InternshipDetailScreenState();
}

class _InternshipDetailScreenState extends State<InternshipDetailScreen> with AutoRefresh {
  late Internship _i = widget.initial;
  bool _loading = true;
  String? _error;
  bool _changed = false;
  bool _saving = false;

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
      final d = await Repo.internship(widget.initial.id);
      if (mounted) setState(() => _i = d);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleSave() async {
    setState(() => _saving = true);
    final ok = await runAction(context, () => _i.isSaved ? Repo.unsave(_i.id) : Repo.save(_i.id));
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) {
        _i = _i.copyWith(isSaved: !_i.isSaved);
        _changed = true;
      }
    });
  }

  Future<void> _apply() async {
    final ok = await showApplySheet(context, _i);
    if (ok == true && mounted) {
      _changed = true;
      await refresh();
      if (!mounted) return;
      await showSuccess(
        context,
        title: 'Your application has been submitted!',
        message: 'The company will review it. Track its status in "Applications".',
      );
    }
  }

  Future<void> _openApplication() async {
    final id = _i.myApplicationId;
    if (id == null) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StudentApplicationScreen(id: id)));
    _changed = true; // e.g. withdrawn there
  }

  /// Why the student cannot apply (null = can apply).
  String? _blockReason(AppUser user) {
    if (user.isPending) return 'Your account is not verified yet';
    if (!_i.isOpen) return 'This internship is closed';
    if (_i.isExpired) return 'The application deadline has passed';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final cs = Theme.of(context).colorScheme;
    final c = categoryColor(_i.categoryColor);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.4), c);
    final reason = _blockReason(user);
    final company = _i.company;

    final body = <Widget>[
      // title block
      Text(_i.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.25)),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        Pill(_i.categoryName, color: c, icon: categoryIcon(_i.categoryIcon)),
        StatusChip(_i.isExpired && _i.isOpen ? 'expired' : _i.status, small: true),
        if (_i.myApplicationStatus != null) StatusChip(_i.myApplicationStatus!, small: true),
      ]),
      const SizedBox(height: 16),
      // company card
      Card(
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CompanyProfileScreen(companyId: _i.companyId))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CompanyLogo(name: _i.companyName, logo: _i.companyLogo, size: 50),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_i.companyName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      if (_i.companyIndustry != null)
                        Text(_i.companyIndustry!, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                      if (company?.address != null) IconText(Icons.place_outlined, company!.address!),
                      if (company?.website != null) IconText(Icons.language_rounded, company!.website!),
                    ],
                  ),
                ),
                Icon(Icons.verified_rounded, color: cs.primary),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
      // info chips grid
      _InfoGrid(items: [
        (Icons.place_outlined, 'Location', _i.location),
        (workTypeIcon(_i.workType), 'Work type', workTypeLabel(_i.workType)),
        (Icons.event_seat_outlined, 'Slots left', '${_i.remainingSlots} / ${_i.slots}'),
        (Icons.timelapse_rounded, 'Duration', '${_i.durationWeeks} weeks'),
        (Icons.play_arrow_rounded, 'Start date', fmtDate(_i.startDate)),
        (Icons.event_busy_rounded, 'Deadline', fmtDate(_i.deadline)),
      ], accent: c),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Expanded(
            child: IconText(Icons.schedule_rounded, deadlineText(_i.daysLeft),
                color: _i.isExpired ? cs.error : ((_i.daysLeft ?? 99) <= 7 ? cs.secondary : null)),
          ),
          IconText(Icons.group_outlined, '${_i.applicants} ${_i.applicants == 1 ? 'applicant' : 'applicants'}'),
        ]),
      ),
      const SectionHeader('Description', icon: Icons.description_outlined),
      Text(_i.description, style: TextStyle(height: 1.55, color: cs.onSurface.withValues(alpha: 0.85))),
      if (_i.requirementList.isNotEmpty) ...[
        const SectionHeader('Requirements', icon: Icons.checklist_rounded),
        for (final r in _i.requirementList)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.check_circle_rounded, size: 18, color: c),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(r, style: const TextStyle(height: 1.4))),
              ],
            ),
          ),
      ],
      if (company?.description != null) ...[
        SectionHeader('About ${_i.companyName}', icon: Icons.business_outlined),
        Text(company!.description!, style: TextStyle(height: 1.5, color: cs.onSurfaceVariant)),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: NoticeCard(icon: Icons.cloud_off_rounded, title: 'Could not refresh the data', message: _error, onTap: refresh),
        ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: refresh,
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 210,
                backgroundColor: dark,
                foregroundColor: Colors.white,
                leading: BackButton(onPressed: () => Navigator.pop(context, _changed)),
                actions: [
                  if (user.isStudent)
                    IconButton(
                      tooltip: _i.isSaved ? 'Remove from saved' : 'Save',
                      onPressed: _saving ? null : _toggleSave,
                      icon: Icon(_i.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, dark]),
                    ),
                    child: Stack(
                      children: [
                        if (_i.coverImage != null) ...[
                          Positioned.fill(child: AppImage(_i.coverImage, fallback: const SizedBox.shrink())),
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [dark.withValues(alpha: 0.35), dark.withValues(alpha: 0.85)],
                                ),
                              ),
                            ),
                          ),
                        ],
                        Positioned(
                          right: -30,
                          top: 20,
                          child: Icon(categoryIcon(_i.categoryIcon), size: 180, color: Colors.white.withValues(alpha: 0.10)),
                        ),
                        Positioned(
                          left: 20,
                          bottom: 22,
                          child: Hero(
                            tag: widget.heroTag,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.2), blurRadius: 16, offset: const Offset(0, 6))
                                ],
                              ),
                              child: Icon(categoryIcon(_i.categoryIcon), color: c, size: 38),
                            ),
                          ),
                        ),
                        if (_i.isFeatured)
                          const Positioned(
                              right: 20, bottom: 26, child: Pill('Featured', icon: Icons.star_rounded, onGradient: true)),
                      ],
                    ),
                  ),
                ),
              ),
              if (_loading) const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                sliver: SliverList.list(
                  children: [
                    for (var k = 0; k < body.length; k++) body[k].animate().fadeIn(delay: (30 * k).ms, duration: 300.ms)
                  ],
                ),
              ),
            ],
          ),
        ),
        // sticky action bar — always its natural height (never stretches over the page).
        // Save lives in the app bar (top-right bookmark).
        bottomNavigationBar: !user.isStudent
            ? null
            : SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    border: Border(top: BorderSide(color: cs.outlineVariant)),
                    boxShadow: softShadow(context),
                  ),
                  child: _i.hasActiveApplication
                      ? _AppliedBar(status: _i.myApplicationStatus!, onView: _openApplication)
                      : reason == null
                          ? LoadingButton(
                              label: _i.myApplicationStatus == 'withdrawn' ? 'Apply again' : 'Apply now',
                              icon: Icons.send_rounded,
                              loading: _loading,
                              onPressed: _apply,
                            )
                          : _BlockedBar(reason: reason),
                ),
              ),
      ),
    );
  }
}

/// Bottom bar when the student already applied: coloured status chip + "View application".
class _AppliedBar extends StatelessWidget {
  final String status;
  final VoidCallback onView;
  const _AppliedBar({required this.status, required this.onView});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your application', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 6),
        Row(
          children: [
            StatusChip(status),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                // the theme's full-width minimum size cannot be used inside a Row
                style: FilledButton.styleFrom(minimumSize: const Size(0, 46), padding: const EdgeInsets.symmetric(horizontal: 12)),
                onPressed: onView,
                icon: const Icon(Icons.assignment_outlined, size: 18),
                label: const Text('View application', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Bottom bar when the student cannot apply (not verified, closed, deadline passed).
class _BlockedBar extends StatelessWidget {
  final String reason;
  const _BlockedBar({required this.reason});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: cs.surfaceContainer, borderRadius: BorderRadius.circular(14)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: cs.onSurfaceVariant),
          const SizedBox(width: 8),
          Flexible(
            child: Text(reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// 2-column grid of info tiles (rows grow with text size).
class _InfoGrid extends StatelessWidget {
  final List<(IconData, String, String)> items;
  final Color accent;
  const _InfoGrid({required this.items, required this.accent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget tile((IconData, String, String) it) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            children: [
              Icon(it.$1, size: 20, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(it.$2, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                    Text(it.$3,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        );
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile(items[i])),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < items.length ? tile(items[i + 1]) : const SizedBox()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
