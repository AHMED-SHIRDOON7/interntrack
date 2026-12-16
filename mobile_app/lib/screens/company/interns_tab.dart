import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/placement_widgets.dart';
import '../placements/placement_detail_screen.dart';
import '../../services/data_sync.dart';

/// Company "Interns": its placements (pending approval, ongoing, completed, ...)
/// → placement detail (dates & supervisor, complete / terminate, reports).
class InternsTab extends StatefulWidget {
  const InternsTab({super.key});

  @override
  State<InternsTab> createState() => _InternsTabState();
}

class _InternsTabState extends State<InternsTab> with AutoRefresh {
  static const _statuses = ['all', 'ongoing', 'pending_approval', 'completed', 'terminated', 'rejected'];
  String _status = 'all';
  late Future<List<Placement>> _future = Repo.placements();

  @override
  Future<void> reloadData() async {
    final f = Repo.placements();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
    if (mounted) AppShell.of(context)?.refreshBadge();
  }

  Future<void> _open(Placement p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PlacementDetailScreen(id: p.id)));
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Column(
      children: [
        if (user != null && user.isPending)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: PendingBanner(role: user.role, note: user.approvalStatus == 'rejected' ? user.approvalNote : null),
          ),
        FilterBar(
          values: _statuses,
          selected: _status,
          labelOf: (s) => s == 'all' ? 'All' : statusLabel(s),
          onSelected: (s) => setState(() => _status = s),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: FutureView<List<Placement>>(
              future: _future,
              onRetry: refresh,
              builder: (all) {
                final list = _status == 'all' ? all : all.where((p) => p.status == _status).toList();
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.badge_outlined,
                    title: all.isEmpty ? 'No interns yet' : 'Nothing here',
                    message: all.isEmpty
                        ? 'When you select an applicant, the placement appears here and waits for coordinator approval.'
                        : 'No interns with this status.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) => PlacementCard(p: list[i], showCompany: false, onTap: () => _open(list[i])).staggered(i),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
