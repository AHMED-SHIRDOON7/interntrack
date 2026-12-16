import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../profiles/company_profile_screen.dart';
import 'account_actions.dart';
import '../../services/data_sync.dart';

/// Coordinator: all companies — search, status filter, view page, approve, block / unblock.
class CompaniesScreen extends StatefulWidget {
  const CompaniesScreen({super.key});

  @override
  State<CompaniesScreen> createState() => _CompaniesScreenState();
}

class _CompaniesScreenState extends State<CompaniesScreen> with AutoRefresh {
  static const _statuses = ['all', 'pending', 'approved', 'blocked'];
  String _status = 'all';
  final _search = TextEditingController();
  late Future<List<Company>> _future = _fetch();

  Future<List<Company>> _fetch() => Repo.coordinatorCompanies(status: _status == 'all' ? null : _status, q: _search.text.trim());

  @override
  void dispose() {
    _search.dispose();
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
  }

  Future<void> _set(Company c, String to) async {
    if (await AccountActions.set(context, isStudent: false, id: c.id, name: c.companyName, to: to)) refresh();
  }

  Future<void> _open(Company c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CompanyProfileScreen(
          companyId: c.id,
          actionsBuilder: (ctx, co, reload) => AccountActionCard(
            isStudent: false,
            status: co.status,
            onSet: (to) async {
              if (await AccountActions.set(ctx, isStudent: false, id: co.id, name: co.companyName, to: to)) reload();
            },
          ),
        ),
      ),
    );
    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Companies')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchField(controller: _search, hint: 'Name, email, industry…', onSearch: refresh),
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
        Expanded(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: FutureView<List<Company>>(
              future: _future,
              onRetry: refresh,
              builder: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                      icon: Icons.domain_disabled_outlined, title: 'No companies', message: 'No companies match this filter.');
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final c = list[i];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                        onTap: () => _open(c),
                        leading: CompanyLogo(name: c.companyName, logo: c.logo, size: 46),
                        title: Text(c.companyName,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text([c.industry, c.address].whereType<String>().join(' · '),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 4, children: [
                            StatusChip(c.status, small: true),
                            if (c.contactPerson != null) Pill(c.contactPerson!, icon: Icons.person_outline_rounded),
                          ]),
                        ]),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Company actions',
                          onSelected: (v) => v == 'view' ? _open(c) : _set(c, v),
                          itemBuilder: (ctx) => AccountActions.menu(ctx, isStudent: false, status: c.status),
                        ),
                      ),
                    ).staggered(i);
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
