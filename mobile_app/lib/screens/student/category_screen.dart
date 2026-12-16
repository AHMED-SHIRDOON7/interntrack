import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'student_actions.dart';

/// All open internships in one category (header in the category colour).
class CategoryScreen extends StatefulWidget {
  final Category category;
  const CategoryScreen({super.key, required this.category});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  String _sort = 'newest';
  late Future<List<Internship>> _future = _load();

  Future<List<Internship>> _load() => Repo.internships(categoryId: widget.category.id, sort: _sort);

  Future<void> _reload() async {
    final f = _load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _open(Internship i) async {
    if (await StudentActions.openDetail(context, i, heroPrefix: 'category')) _reload();
  }

  Future<void> _toggleSave(Internship i) async {
    if (await StudentActions.toggleSave(context, i) != null) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = categoryColor(widget.category.color);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.35), c);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 180,
              backgroundColor: dark,
              foregroundColor: Colors.white,
              title: Text(widget.category.name),
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [c, dark], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -20,
                        bottom: -30,
                        child: Icon(categoryIcon(widget.category.icon), size: 170, color: Colors.white.withValues(alpha: 0.13))
                            .animate()
                            .rotate(begin: -0.08, end: 0, duration: 700.ms, curve: Curves.easeOutBack),
                      ),
                      Positioned(
                        left: 20,
                        bottom: 18,
                        child: Pill('${widget.category.openInternships} open ${widget.category.openInternships == 1 ? 'internship' : 'internships'}', icon: Icons.work_outline_rounded, onGradient: true),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'Sort',
                  icon: const Icon(Icons.sort_rounded),
                  initialValue: _sort,
                  onSelected: (v) {
                    _sort = v;
                    _reload();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'newest', child: Text('Newest first')),
                    PopupMenuItem(value: 'deadline', child: Text('Closest deadline')),
                  ],
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<Internship>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const SizedBox(height: 600, child: ListSkeleton(count: 3));
                  }
                  if (snap.hasError) {
                    return SizedBox(height: 420, child: ErrorState(message: '${snap.error}', onRetry: _reload));
                  }
                  final list = snap.data!;
                  if (list.isEmpty) {
                    return EmptyState(
                      inline: true,
                      icon: categoryIcon(widget.category.icon),
                      title: 'Nothing yet',
                      message: 'There are no open internships in this category right now. Check back later.',
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: Column(children: [
                      for (var i = 0; i < list.length; i++)
                        InternshipCard(
                          internship: list[i],
                          heroPrefix: 'category',
                          onTap: () => _open(list[i]),
                          onToggleSave: () => _toggleSave(list[i]),
                        ).staggered(i),
                    ]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
