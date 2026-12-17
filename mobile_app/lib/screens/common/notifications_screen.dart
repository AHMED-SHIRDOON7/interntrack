import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import 'notification_target.dart';
import '../../services/data_sync.dart';
import '../../theme/app_theme.dart';

/// Notifications grouped Today / Earlier. Tap = mark as read AND open what it is about
/// ([openNotificationTarget]); swipe = mark as read.
class NotificationsScreen extends StatefulWidget {
  /// Switches the shell's bottom-navigation tab (account → Home, placement → My Internship …).
  final ValueChanged<int>? onGoTab;
  const NotificationsScreen({super.key, this.onGoTab});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with AutoRefresh {
  late Future<List<AppNotification>> _future;
  List<AppNotification>? _items;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<AppNotification>> _load() async {
    final v = await Repo.notifications();
    if (mounted) setState(() => _items = v);
    return v;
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
  }

  Future<void> _markRead(AppNotification n) async {
    if (n.isRead) return;
    try {
      await Repo.markRead(n.id);
      if (mounted) {
        setState(() => _items = [
              for (final x in _items ?? <AppNotification>[])
                x.id == n.id
                    ? AppNotification(id: x.id, userId: x.userId, userType: x.userType, title: x.title, message: x.message, type: x.type, isRead: true, createdAt: x.createdAt)
                    : x
            ]);
      }
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _readAll() async {
    final ok = await runAction(context, Repo.markAllRead);
    if (ok) refresh();
  }

  static IconData _icon(String type) => switch (type) {
        'application' => Icons.assignment_outlined,
        'placement' => Icons.work_outline_rounded,
        'progress' => Icons.event_note_outlined,
        'evaluation' => Icons.workspace_premium_outlined,
        'post' => Icons.dynamic_feed_outlined,
        _ => Icons.person_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items?.any((n) => !n.isRead) ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (hasUnread)
            TextButton.icon(onPressed: _readAll, icon: const Icon(Icons.done_all_rounded), label: const Text('Mark all read')),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<List<AppNotification>>(
          future: _future,
          onRetry: refresh,
          builder: (fetched) {
            final list = _items ?? fetched;
            if (list.isEmpty) {
              return const EmptyState(icon: Icons.notifications_none_rounded, title: 'No notifications', message: 'You will see new updates here as they happen.');
            }
            final now = DateTime.now();
            bool isToday(AppNotification n) {
              final d = DateTime.tryParse(n.createdAt ?? '');
              return d != null && d.year == now.year && d.month == now.month && d.day == now.day;
            }

            final today = list.where(isToday).toList();
            final earlier = list.where((n) => !isToday(n)).toList();
            var k = 0;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('Tap to open · swipe sideways to mark as read',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
                if (today.isNotEmpty) const SectionHeader('Today', icon: Icons.today_rounded),
                for (final n in today) _tile(n).staggered(k++),
                if (earlier.isNotEmpty) const SectionHeader('Earlier', icon: Icons.history_rounded),
                for (final n in earlier) _tile(n).staggered(k++),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tile(AppNotification n) {
    final cs = Theme.of(context).colorScheme;
    final card = Card(
      child: InkWell(
        key: ValueKey('notification-${n.id}'),
        onTap: () {
          _markRead(n);
          openNotificationTarget(context, n, goTab: widget.onGoTab);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: (n.isRead ? cs.onSurfaceVariant : cs.primary).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon(n.type), color: n.isRead ? cs.onSurfaceVariant : cs.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(n.message, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, height: 1.35)),
                    const SizedBox(height: 6),
                    Text(timeAgo(n.createdAt), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11)),
                  ],
                ),
              ),
              if (!n.isRead)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(top: 4, left: 6),
                  decoration: BoxDecoration(color: cs.secondary, shape: BoxShape.circle),
                ),
            ],
          ),
        ),
      ),
    );
    if (n.isRead) return card;
    return Dismissible(
      key: ValueKey('n-${n.id}'),
      direction: DismissDirection.horizontal,
      confirmDismiss: (_) async {
        await _markRead(n);
        return false; // keep it in the list, now marked as read
      },
      background: _swipeBg(Alignment.centerLeft),
      secondaryBackground: _swipeBg(Alignment.centerRight),
      child: card,
    );
  }

  Widget _swipeBg(Alignment a) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: a,
      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mark_email_read_rounded, color: cs.onPrimary),
          const SizedBox(width: 6),
          Text('Read', style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
