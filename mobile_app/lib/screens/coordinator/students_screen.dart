import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../profiles/student_profile_screen.dart';
import 'account_actions.dart';
import '../../services/data_sync.dart';

/// Coordinator: all students — search, status filter, view profile, verify, block / unblock.
class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> with AutoRefresh {
  static const _statuses = ['all', 'pending', 'verified', 'blocked'];
  String _status = 'all';
  final _search = TextEditingController();
  late Future<List<Student>> _future = _fetch();

  Future<List<Student>> _fetch() => Repo.coordinatorStudents(status: _status == 'all' ? null : _status, q: _search.text.trim());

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

  Future<void> _set(Student s, String to) async {
    if (await AccountActions.set(context, isStudent: true, id: s.id, name: s.fullName, to: to)) refresh();
  }

  Future<void> _open(Student s) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentProfileScreen(
          studentId: s.id,
          actionsBuilder: (ctx, st, reload) => AccountActionCard(
            isStudent: true,
            status: st.status,
            onSet: (to) async {
              if (await AccountActions.set(ctx, isStudent: true, id: st.id, name: st.fullName, to: to)) reload();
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
      appBar: AppBar(title: const Text('Students')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SearchField(controller: _search, hint: 'Name, email, institution…', onSearch: refresh),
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
            child: FutureView<List<Student>>(
              future: _future,
              onRetry: refresh,
              builder: (list) {
                if (list.isEmpty) {
                  return const EmptyState(
                      icon: Icons.person_off_outlined, title: 'No students', message: 'No students match this filter.');
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                        onTap: () => _open(s),
                        leading: AppAvatar(name: s.fullName, photo: s.photo, size: AvatarSize.m),
                        title: Text(s.fullName,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text([s.department, s.institution].whereType<String>().join(' · '),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 4, children: [
                            StatusChip(s.status, small: true),
                            if (s.gpa != null) Pill('GPA ${s.gpa!.toStringAsFixed(2)}'),
                            if (s.cvFile != null) const Pill('CV', icon: Icons.picture_as_pdf_outlined),
                          ]),
                        ]),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Student actions',
                          onSelected: (v) => v == 'view' ? _open(s) : _set(s, v),
                          itemBuilder: (ctx) => AccountActions.menu(ctx, isStudent: true, status: s.status),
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
