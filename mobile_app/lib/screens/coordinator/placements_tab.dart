import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/placement_widgets.dart';
import '../placements/placement_detail_screen.dart';
import '../../services/data_sync.dart';

/// Coordinator "Placements monitor" (SPEC section 7): search, status chips,
/// company filter and the "no report 7+ days" flag.
class PlacementsMonitorTab extends StatefulWidget {
  const PlacementsMonitorTab({super.key});

  @override
  State<PlacementsMonitorTab> createState() => _PlacementsMonitorTabState();
}

class _PlacementsMonitorTabState extends State<PlacementsMonitorTab> with AutoRefresh {
  static const _statuses = ['all', 'pending_approval', 'ongoing', 'completed', 'terminated', 'rejected'];

  final _search = TextEditingController();
  String _status = 'all';
  Company? _company;
  bool _inactiveOnly = false;
  late Future<List<Placement>> _future = _load();

  Future<List<Placement>> _load() => Repo.placements(
        status: _status == 'all' ? null : _status,
        companyId: _company?.id,
        inactiveOnly: _inactiveOnly,
        q: _search.text.trim(),
      );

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
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickCompany() async {
    final picked = await showAppSheet<Object>(context, builder: (_) => const _CompanyPicker());
    if (picked == null) return; // dismissed
    _company = picked is Company ? picked : null; // false = "All companies"
    refresh();
  }

  Future<void> _open(Placement p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PlacementDetailScreen(id: p.id)));
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchField(controller: _search, hint: 'Search student, internship, company…', onSearch: refresh),
        ),
        FilterBar(
          values: _statuses,
          selected: _status,
          labelOf: (s) => s == 'all' ? 'All' : statusLabel(s),
          onSelected: (s) {
            _status = s;
            refresh();
          },
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              FilterChip(
                avatar: const Icon(Icons.notification_important_outlined, size: 18),
                label: const Text('No report 7+ days'),
                selected: _inactiveOnly,
                onSelected: (v) {
                  _inactiveOnly = v;
                  refresh();
                },
              ),
              const SizedBox(width: 8),
              InputChip(
                avatar: const Icon(Icons.business_rounded, size: 18),
                label: Text(_company?.companyName ?? 'All companies'),
                selected: _company != null,
                onPressed: _pickCompany,
                onDeleted: _company == null
                    ? null
                    : () {
                        _company = null;
                        refresh();
                      },
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: FutureView<List<Placement>>(
              future: _future,
              onRetry: refresh,
              builder: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.work_history_outlined,
                    title: 'No placements',
                    message: 'No placements match your filters. Placements appear here when a company selects an applicant.',
                  );
                }
                final inactive = list.where((p) => p.inactive).length;
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length + 1,
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${list.length} ${list.length == 1 ? 'placement' : 'placements'}'
                          '${inactive > 0 ? ' · $inactive without a report for 7+ days' : ''}',
                          style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      );
                    }
                    final p = list[i - 1];
                    return PlacementCard(p: p, onTap: () => _open(p)).staggered(i - 1);
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Sheet listing the companies; pops a [Company] or false for "All companies".
class _CompanyPicker extends StatefulWidget {
  const _CompanyPicker();

  @override
  State<_CompanyPicker> createState() => _CompanyPickerState();
}

class _CompanyPickerState extends State<_CompanyPicker> {
  late Future<List<Company>> _future = Repo.coordinatorCompanies();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHeader(title: 'Filter by company', icon: Icons.business_rounded),
        FutureBuilder<List<Company>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return ListTile(
                title: const Text('Could not load companies'),
                trailing: TextButton(
                    onPressed: () => setState(() {
                          _future = Repo.coordinatorCompanies();
                        }), child: const Text('Retry')),
              );
            }
            return Column(children: [
              ListTile(
                leading: const Icon(Icons.select_all_rounded),
                title: const Text('All companies'),
                onTap: () => Navigator.pop(context, false),
              ),
              for (final c in snap.data!)
                ListTile(
                  leading: const Icon(Icons.business_outlined),
                  title: Text(c.companyName),
                  subtitle: Text(c.industry ?? ''),
                  trailing: StatusChip(c.status, small: true),
                  onTap: () => Navigator.pop(context, c),
                ),
            ]);
          },
        ),
      ],
    );
  }
}
