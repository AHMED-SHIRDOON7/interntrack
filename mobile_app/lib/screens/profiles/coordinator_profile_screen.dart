import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/data_sync.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';
import '../../widgets/profile_header.dart';
import '../common/edit_profile_screen.dart';

/// Public profile of a coordinator (any role): cover, photo, name + blue badge,
/// position, bio, followers / posts counts, Follow / Following, and their posts below.
class CoordinatorProfileScreen extends StatefulWidget {
  final int coordinatorId;
  const CoordinatorProfileScreen({super.key, required this.coordinatorId});

  @override
  State<CoordinatorProfileScreen> createState() => _CoordinatorProfileScreenState();
}

class _CoordinatorProfileScreenState extends State<CoordinatorProfileScreen> with AutoRefresh {
  late Future<CoordinatorPublic> _future = Repo.coordinatorPublic(widget.coordinatorId);
  bool _busy = false;

  @override
  Future<void> reloadData() async {
    final f = Repo.coordinatorPublic(widget.coordinatorId);
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _toggleFollow(CoordinatorPublic k) async {
    if (_busy) return;
    if (k.isFollowing) {
      final ok = await confirm(context, 'Unfollow ${k.fullName}?', 'You will no longer get notifications about new posts.',
          confirmLabel: 'Unfollow', icon: Icons.person_remove_outlined);
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    await runAction(context, () async {
      final (_, _, msg) = await Repo.toggleFollow(k.id);
      return msg;
    });
    if (!mounted) return;
    setState(() => _busy = false);
    refresh();
  }

  Widget _followButton(CoordinatorPublic k) {
    if (k.isMe) {
      return OutlinedButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen())),
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: const Text('Edit profile'),
      );
    }
    if (!k.canFollow) return const SizedBox.shrink();
    final child = _busy
        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(k.isFollowing ? 'Following' : 'Follow');
    return k.isFollowing
        ? OutlinedButton.icon(
            key: const ValueKey('follow-button'),
            onPressed: () => _toggleFollow(k),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: child,
          )
        : FilledButton.icon(
            key: const ValueKey('follow-button'),
            onPressed: () => _toggleFollow(k),
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: child,
          );
  }

  Widget _header(CoordinatorPublic k) {
    final cs = Theme.of(context).colorScheme;
    Widget stat(int n, String label) => Expanded(
          child: Column(children: [
            AnimatedCounter(n.toDouble(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ProfileHeader(
        name: k.fullName,
        role: Roles.coordinator,
        subtitle: k.position,
        photo: k.photo,
        coverPhoto: k.coverPhoto,
        verified: true,
        trailing: _followButton(k),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(children: [
                stat(k.followerCount, k.followerCount == 1 ? 'Follower' : 'Followers'),
                Container(width: 1, height: 34, color: cs.outlineVariant),
                stat(k.postCount, k.postCount == 1 ? 'Post' : 'Posts'),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          ProfileSection(title: 'About', icon: Icons.info_outline_rounded, children: [
            Text(
              k.bio ?? (k.isMe ? 'Add a short bio in Edit profile so people know what you post about.' : 'No bio yet.'),
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
            ),
            if (k.createdAt != null) ...[
              const SizedBox(height: 8),
              InfoRow(Icons.calendar_month_outlined, 'Member since', fmtDate(k.createdAt)),
            ],
          ]),
          const SizedBox(height: 4),
          const SectionHeader('Posts', icon: Icons.dynamic_feed_outlined),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<CoordinatorPublic>(
      future: _future,
      onRetry: refresh,
      scaffoldTitle: 'Coordinator',
      loading: const DetailSkeleton(),
      builder: (k) => Scaffold(
        body: PostFeed(
          coordinatorId: k.id,
          header: _header(k),
          onRefresh: refresh,
          padding: const EdgeInsets.only(bottom: 32),
          postMargin: const EdgeInsets.symmetric(horizontal: 12),
          empty: EmptyState(
            inline: true,
            icon: Icons.dynamic_feed_outlined,
            title: 'No posts yet',
            message: k.isMe ? 'Your posts will appear here.' : '${k.fullName} has not posted anything for you yet.',
          ),
        ),
      ),
    );
  }
}
