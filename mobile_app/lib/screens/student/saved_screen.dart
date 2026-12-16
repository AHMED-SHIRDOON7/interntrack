import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import 'student_actions.dart';
import '../../services/data_sync.dart';

/// Saved (bookmarked) internships.
class SavedScreen extends StatefulWidget {
  /// Switches the shell to the Explore tab (the shell is not an ancestor of a pushed route).
  final VoidCallback? onExplore;
  const SavedScreen({super.key, this.onExplore});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> with AutoRefresh {
  late Future<List<Internship>> _future = Repo.savedInternships();

  @override
  Future<void> reloadData() async {
    final f = Repo.savedInternships();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _unsave(Internship i) async {
    if (await StudentActions.toggleSave(context, i) != null) refresh();
  }

  Future<void> _open(Internship i) async {
    if (await StudentActions.openDetail(context, i, heroPrefix: 'saved')) refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saved')),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<List<Internship>>(
          future: _future,
          onRetry: refresh,
          builder: (list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.bookmark_border_rounded,
                title: 'Nothing saved',
                message: 'Tap the bookmark icon on any internship to come back to it later.',
                action: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onExplore?.call();
                  },
                  icon: const Icon(Icons.explore_rounded),
                  label: const Text('Browse internships'),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              itemBuilder: (_, i) => InternshipCard(
                internship: list[i],
                heroPrefix: 'saved',
                onTap: () => _open(list[i]),
                onToggleSave: () => _unsave(list[i]),
              ).staggered(i),
            );
          },
        ),
      ),
    );
  }
}
