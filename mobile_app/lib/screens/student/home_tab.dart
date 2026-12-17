import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';
import '../common/posts_screen.dart';
import '../common/edit_profile_screen.dart';
import 'category_screen.dart';
import 'saved_screen.dart';
import 'student_actions.dart';
import 'student_shell.dart';
import '../../services/data_sync.dart';

class _HomeData {
  final Map<String, dynamic> dash;
  final List<Category> categories;
  final List<Internship> featured;
  final List<Internship> newest;
  final Post? latestPost;
  _HomeData(this.dash, this.categories, this.featured, this.newest, this.latestPost);
}

/// Student Home: solid blue header, search, "Needs attention" (interviews), small stat grid,
/// placement card, profile-completion card, latest post, category grid, Featured carousel, Newest list.
class StudentHomeTab extends StatefulWidget {
  const StudentHomeTab({super.key});

  @override
  State<StudentHomeTab> createState() => _StudentHomeTabState();
}

class _StudentHomeTabState extends State<StudentHomeTab> with AutoRefresh {
  late Future<_HomeData> _future = _load();

  Future<_HomeData> _load() async {
    final r = await Future.wait([
      Repo.dashboard(),
      Repo.categories(),
      Repo.internships(featured: true),
      Repo.internships(sort: 'newest'),
      Repo.posts(perPage: 1),
    ]);
    final posts = (r[4] as PostPage).items;
    return _HomeData(
      r[0] as Map<String, dynamic>,
      r[1] as List<Category>,
      r[2] as List<Internship>,
      (r[3] as List<Internship>).take(5).toList(),
      posts.isEmpty ? null : posts.first,
    );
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
    if (!mounted) return;
    AppShell.of(context)?.refreshBadge();
    context.read<AuthProvider>().refresh().catchError((_) {}); // account status / completion
  }

  Future<void> _open(Internship i, String prefix) async {
    final changed = await StudentActions.openDetail(context, i, heroPrefix: prefix);
    if (changed) refresh();
  }

  Future<void> _toggleSave(Internship i) async {
    final v = await StudentActions.toggleSave(context, i);
    if (v != null) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    return RefreshIndicator(
      onRefresh: refresh,
      child: FutureView<_HomeData>(
        future: _future,
        onRetry: refresh,
        loading: const HomeSkeleton(),
        builder: (d) {
          final completion = (d.dash['profile_completion'] as num?)?.toInt() ?? 0;
          final placementStatus = d.dash['placement_status'] as String?;
          final progress = (d.dash['progress_percent'] as num?)?.toInt() ?? 0;
          int n(String key) => (d.dash[key] as num?)?.toInt() ?? 0;
          void go(int tab) => AppShell.of(context)?.goTo(tab);
          var k = 0;
          Widget s(Widget w) => w.staggered(k++);
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.m, AppSpace.s, AppSpace.m, AppSpace.l),
            children: [
              s(HeaderCard(
                subtitle: greeting(),
                title: user.name,
                lines: [
                  placementStatus == 'ongoing'
                      ? 'Internship progress: $progress%'
                      : '${n('open_applications')} open applications · ${n('saved')} saved',
                ],
              )),
              if (user.isPending) s(PendingBanner(role: user.role, note: user.approvalStatus == 'rejected' ? user.approvalNote : null)),
              s(_SearchLauncher(onTap: () => go(StudentTabs.explore))),
              const SizedBox(height: AppSpace.m),
              s(NeedsAttention([
                AttentionItem(n('interviews'), 'Interviews scheduled', Icons.event_available_outlined,
                    onTap: () => go(StudentTabs.applications)),
              ])),
              s(StatGrid([
                StatCard(
                    label: 'Applications',
                    value: n('applications'),
                    icon: Icons.description_rounded,
                    onTap: () => go(StudentTabs.applications)),
                StatCard(
                    label: 'Open applications',
                    value: n('open_applications'),
                    icon: Icons.hourglass_top_rounded,
                    onTap: () => go(StudentTabs.applications)),
                StatCard(
                    label: 'Saved',
                    value: n('saved'),
                    icon: Icons.bookmark_rounded,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedScreen()))),
                StatCard(
                    label: 'Interviews', value: n('interviews'), icon: Icons.event_available_rounded, onTap: () => go(StudentTabs.applications)),
              ])),
              if (placementStatus != null)
                s(_PlacementTeaser(
                  status: placementStatus,
                  progress: progress,
                  onTap: () => AppShell.of(context)?.goTo(StudentTabs.myInternship),
                )),
              if (completion < 100) s(_CompletionCard(percent: completion)),
              if (d.latestPost != null)
                s(LatestPostBanner(
                  d.latestPost!,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostsScreen())),
                )),
              s(const SectionHeader('Categories')),
              s(_CategoryGrid(
                categories: d.categories,
                onTap: (c) => Navigator.push(context, MaterialPageRoute(builder: (_) => CategoryScreen(category: c))),
              )),
              if (d.featured.isNotEmpty) ...[
                s(const SectionHeader('Featured')),
                s(_FeaturedCarousel(items: d.featured, onTap: (i) => _open(i, 'featured'))),
              ],
              s(SectionHeader(
                'Newest',
                actionLabel: 'See all',
                onAction: () => AppShell.of(context)?.goTo(StudentTabs.explore),
              )),
              if (d.newest.isEmpty)
                const EmptyState(inline: true, icon: Icons.work_off_outlined, message: 'There are no open internships right now.')
              else
                for (final i in d.newest)
                  s(InternshipCard(
                    internship: i,
                    heroPrefix: 'home',
                    onTap: () => _open(i, 'home'),
                    onToggleSave: () => _toggleSave(i),
                  )),
            ],
          );
        },
      ),
    );
  }
}

class _SearchLauncher extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchLauncher({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      child: Material(
        color: cs.surface,
        shape: StadiumBorder(side: BorderSide(color: cs.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Search internships, companies, cities...',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
                ),
                Icon(Icons.tune_rounded, color: cs.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlacementTeaser extends StatelessWidget {
  final String status;
  final int progress;
  final VoidCallback onTap;
  const _PlacementTeaser({required this.status, required this.progress, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ongoing = status == 'ongoing';
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                IconBadge(ongoing ? Icons.work_history_rounded : Icons.pending_actions_rounded, size: 40),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ongoing ? 'Your internship' : 'Your placement',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                    Text(ongoing ? 'Don\'t forget this week\'s report.' : 'You were selected! Approval is pending.',
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                  ]),
                ),
                if (!ongoing) const StatusChip('pending_approval', small: true),
                Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ]),
              if (ongoing) ...[
                const SizedBox(height: AppSpace.s),
                Row(children: [
                  Expanded(child: ProgressBar(progress)),
                  const SizedBox(width: AppSpace.s),
                  Text('$progress%', style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletionCard extends StatelessWidget {
  final int percent;
  const _CompletionCard({required this.percent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ProgressRing(percent: percent, size: 56, stroke: 6, color: cs.secondary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Complete your profile', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      const SizedBox(height: 2),
                      Text('A complete profile and CV increase your chances of being selected.',
                          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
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

/// 4-per-row grid built from Rows (rows grow with large text → no overflow).
class _CategoryGrid extends StatelessWidget {
  final List<Category> categories;
  final ValueChanged<Category> onTap;
  const _CategoryGrid({required this.categories, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const perRow = 4;
    final rows = <Widget>[];
    for (var i = 0; i < categories.length; i += perRow) {
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var j = i; j < i + perRow; j++)
            Expanded(
              child: j < categories.length
                  ? CategoryTile(category: categories[j], onTap: () => onTap(categories[j]))
                      .animate(delay: (40 * j).ms)
                      .fadeIn(duration: 300.ms)
                      .scale(begin: const Offset(0.8, 0.8), curve: Curves.easeOutBack)
                  : const SizedBox(),
            ),
        ],
      ));
    }
    return Column(children: rows);
  }
}

/// Swipeable Featured carousel with page indicator; auto-advances every 5 s.
class _FeaturedCarousel extends StatefulWidget {
  final List<Internship> items;
  final ValueChanged<Internship> onTap;
  const _FeaturedCarousel({required this.items, required this.onTap});

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  final _pc = PageController(viewportFraction: 0.9);
  int _page = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pc.hasClients || widget.items.length < 2) return;
      final next = (_page + 1) % widget.items.length;
      _pc.animateToPage(next, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final height = 150 + 50 * scale;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView.builder(
            controller: _pc,
            padEnds: false,
            itemCount: widget.items.length,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (_, i) => AnimatedBuilder(
              animation: _pc,
              builder: (context, child) {
                var t = 1.0;
                if (_pc.hasClients && _pc.position.haveDimensions) {
                  t = (1 - ((_pc.page ?? 0) - i).abs() * 0.08).clamp(0.9, 1.0);
                }
                return Transform.scale(scale: t, child: child);
              },
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: FeaturedCard(internship: widget.items[i], onTap: () => widget.onTap(widget.items[i])),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        PageDots(count: widget.items.length, index: _page),
      ],
    );
  }
}
