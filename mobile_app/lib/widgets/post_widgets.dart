import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../screens/common/posts_screen.dart';
import '../screens/profiles/coordinator_profile_screen.dart';
import '../services/data_sync.dart';
import '../services/repository.dart';
import '../theme/app_theme.dart';
import '../utils/ui.dart';
import 'common.dart';
import 'media.dart';

// =============================================================
//  Facebook-style posts: reaction styles, PostCard, comments and
//  reactions sheets, paginated PostFeed.
// =============================================================

/// Icon, colour and label of a reaction type.
class ReactionStyle {
  final IconData icon;
  final String label;
  final Color Function(ColorScheme cs) _color;
  const ReactionStyle._(this.icon, this.label, this._color);

  Color color(BuildContext context) => _color(Theme.of(context).colorScheme);

  static ReactionStyle of(String type) => switch (type) {
        Reactions.love => ReactionStyle._(Icons.favorite_rounded, 'Love', (_) => AppColors.reactionLove),
        Reactions.care => ReactionStyle._(Icons.volunteer_activism_rounded, 'Care', (_) => AppColors.reactionCare),
        _ => ReactionStyle._(Icons.thumb_up_alt_rounded, 'Like', (cs) => cs.primary),
      };
}

/// Round coloured reaction icon (white glyph), as in the reaction summary row.
class ReactionIcon extends StatelessWidget {
  final String type;
  final double size;
  const ReactionIcon(this.type, {super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    final st = ReactionStyle.of(type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: st.color(context),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.surface, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Icon(st.icon, size: size * 0.55, color: Colors.white),
    );
  }
}

String audienceLabel(String a) => switch (a) {
      'students' => 'Students',
      'companies' => 'Companies',
      _ => 'Everyone',
    };

IconData audienceIcon(String a) => switch (a) {
      'students' => Icons.school_outlined,
      'companies' => Icons.business_outlined,
      _ => Icons.public_rounded,
    };

/// Opens the public profile of a coordinator.
void openCoordinatorProfile(BuildContext context, int id) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => CoordinatorProfileScreen(coordinatorId: id)));

/// Long-press picker above [anchor]: like / love / care. Returns the chosen type.
Future<String?> showReactionPicker(BuildContext context, Rect anchor) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close reactions',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, a1, a2) {
      final size = MediaQuery.sizeOf(ctx);
      const w = 196.0, h = 60.0;
      final left = anchor.left.clamp(8.0, math.max(8.0, size.width - w - 8)).toDouble();
      final top = (anchor.top - h - 8).clamp(MediaQuery.paddingOf(ctx).top + 8, math.max(8.0, size.height - h - 8)).toDouble();
      final cs = Theme.of(ctx).colorScheme;
      return Stack(children: [
        Positioned(
          left: left,
          top: top,
          child: Material(
            elevation: 8,
            color: cs.surfaceContainerHigh,
            shape: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, t) in Reactions.all.indexed)
                  Tooltip(
                    message: ReactionStyle.of(t).label,
                    child: InkResponse(
                      key: ValueKey('react-$t'),
                      radius: 26,
                      onTap: () => Navigator.pop(ctx, t),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: ReactionIcon(t, size: 44),
                      ),
                    ).animate().scale(
                        begin: const Offset(0.3, 0.3), delay: (40 * i).ms, duration: 260.ms, curve: Curves.easeOutBack),
                  ),
              ]),
            ),
          ),
        ),
      ]);
    },
    transitionBuilder: (ctx, a, a2, child) => FadeTransition(opacity: a, child: child),
  );
}

// =============================================================
//  POST CARD
// =============================================================
class PostCard extends StatefulWidget {
  final Post post;

  /// false inside that coordinator's own profile (avatar / name do not open it again).
  final bool openProfileOnTap;

  /// Called with the updated post (reaction, comment count, follow, pin, edit) or after delete.
  final ValueChanged<Post>? onChanged;
  final VoidCallback? onDeleted;

  const PostCard(this.post, {super.key, this.openProfileOnTap = true, this.onChanged, this.onDeleted});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late Post _post = widget.post;
  final _likeKey = GlobalKey();
  bool _reacting = false;

  @override
  void didUpdateWidget(PostCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.post, widget.post)) _post = widget.post;
  }

  void _set(Post p) {
    setState(() => _post = p);
    widget.onChanged?.call(p);
  }

  Future<void> _react(String type) async {
    if (_reacting) return;
    final before = _post;
    _reacting = true;
    _set(_post.withReaction(type)); // optimistic
    try {
      final (fresh, _) = await Repo.react(_post.id, type);
      if (mounted) _set(fresh);
    } catch (e) {
      if (mounted) {
        _set(before);
        showMsg(context, '$e', error: true);
      }
    } finally {
      _reacting = false;
    }
  }

  /// Tap: no reaction → Like; any reaction → remove it (send the same type again).
  void _tapLike() => _react(_post.myReaction ?? Reactions.like);

  Future<void> _longPressLike() async {
    final box = _likeKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final t = await showReactionPicker(context, rect);
    if (t != null && t != _post.myReaction) _react(t);
  }

  Future<void> _follow() async {
    await runAction(context, () async {
      final (following, _, msg) = await Repo.toggleFollow(_post.coordinatorId);
      if (mounted) _set(_post.copyWith(isFollowing: following));
      return msg;
    });
  }

  Future<void> _edit() async {
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PostFormScreen(post: _post)));
  }

  Future<void> _togglePin() async {
    await runAction(context, () async {
      final (p, msg) = await Repo.togglePin(_post.id);
      if (mounted) _set(p);
      return msg;
    });
  }

  Future<void> _delete() async {
    final ok = await confirm(context, 'Delete post?', 'The post, its reactions and comments will be removed for everyone.',
        destructive: true, confirmLabel: 'Delete', icon: Icons.delete_forever_rounded);
    if (!ok || !mounted) return;
    if (await runAction(context, () => Repo.deletePost(_post.id))) widget.onDeleted?.call();
  }

  void _openComments() => showCommentsSheet(context, _post, onCount: (n) {
        if (mounted && n != _post.commentCount) _set(_post.copyWith(commentCount: n));
      });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = _post;
    final user = context.watch<AuthProvider>().user;
    final canFollow = user != null && !user.isCoordinator && !p.isFollowing && !p.isMine;
    final openProfile = widget.openProfileOnTap ? () => openCoordinatorProfile(context, p.coordinatorId) : null;
    final meta = TextStyle(color: cs.onSurfaceVariant, fontSize: 12);
    final mine = p.myReaction == null ? null : ReactionStyle.of(p.myReaction!);

    return Card(
      key: ValueKey('post-${p.id}'),
      clipBehavior: Clip.antiAlias,
      shape: p.pinned
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: cs.secondary.withValues(alpha: 0.6), width: 1.2))
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ---------- header ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(name: p.coordinator.name, photo: p.coordinator.photo, onTap: openProfile),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: GestureDetector(
                            onTap: openProfile,
                            child: Text(p.coordinator.name,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const VerifiedBadge(size: 15),
                        if (canFollow) ...[
                          Text(' · ', style: meta),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: _follow,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                              child: Text('Follow', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                            ),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          Text(timeAgo(p.createdAt), style: meta),
                          if (p.edited) Text('· Edited', style: meta),
                          Text('·', style: meta),
                          Tooltip(message: audienceLabel(p.audience), child: Icon(audienceIcon(p.audience), size: 14, color: cs.onSurfaceVariant)),
                          if (p.pinned) Pill('Pinned', icon: Icons.push_pin_rounded, color: cs.secondary),
                        ],
                      ),
                    ],
                  ),
                ),
                if (p.isMine)
                  PopupMenuButton<String>(
                    tooltip: 'Post actions',
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (v) => switch (v) {
                      'edit' => _edit(),
                      'pin' => _togglePin(),
                      _ => _delete(),
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
                      PopupMenuItem(
                        value: 'pin',
                        child: ListTile(
                          leading: Icon(p.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
                          title: Text(p.pinned ? 'Unpin' : 'Pin to top'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(Icons.delete_outline_rounded, color: cs.error),
                          title: Text('Delete', style: TextStyle(color: cs.error)),
                        ),
                      ),
                    ],
                  )
                else
                  const SizedBox(width: 10),
              ],
            ),
          ),
          // ---------- text ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (p.title != null) ...[
                Text(p.title!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 4),
              ],
              ExpandableText(p.text),
            ]),
          ),
          // ---------- image ----------
          if (p.image != null)
            GestureDetector(
              onTap: () => showImageViewer(context, p.image!, title: p.title ?? p.coordinator.name),
              child: AppImage(p.image, height: 220, width: double.infinity),
            ),
          // ---------- counts ----------
          if (p.reactionCount > 0 || p.commentCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
              child: Row(children: [
                if (p.reactionCount > 0)
                  Flexible(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => showReactionsSheet(context, p),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          SizedBox(
                            width: 18.0 + (p.topReactions.length - 1) * 13,
                            height: 20,
                            child: Stack(children: [
                              for (final (i, t) in p.topReactions.indexed)
                                Positioned(left: i * 13.0, child: ReactionIcon(t, size: 20)),
                            ]),
                          ),
                          const SizedBox(width: 6),
                          Flexible(child: Text('${p.reactionCount}', style: meta.copyWith(fontSize: 13))),
                        ]),
                      ),
                    ),
                  ),
                const Spacer(),
                if (p.commentCount > 0)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _openComments,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Text('${p.commentCount} ${p.commentCount == 1 ? 'comment' : 'comments'}', style: meta.copyWith(fontSize: 13)),
                    ),
                  ),
              ]),
            ),
          Divider(height: 12, indent: 14, endIndent: 14, color: cs.outlineVariant.withValues(alpha: 0.6)),
          // ---------- actions ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
            child: Row(children: [
              Expanded(
                child: InkWell(
                  key: _likeKey,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  onTap: _tapLike,
                  onLongPress: _longPressLike,
                  child: _ActionLabel(
                    icon: mine?.icon ?? Icons.thumb_up_alt_outlined,
                    label: mine?.label ?? 'Like',
                    color: mine?.color(context),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  onTap: _openComments,
                  child: const _ActionLabel(icon: Icons.mode_comment_outlined, label: 'Comment'),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ActionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  const _ActionLabel({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
          child: Icon(icon, key: ValueKey(icon), size: 20, color: c),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 13.5)),
        ),
      ]),
    );
  }
}

/// Text cut after [maxLines] with a "See more" / "See less" link.
class ExpandableText extends StatefulWidget {
  final String text;
  final int maxLines;
  const ExpandableText(this.text, {super.key, this.maxLines = 5});

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final style = TextStyle(color: cs.onSurface, height: 1.45, fontSize: 14);
    return LayoutBuilder(builder: (context, c) {
      final tp = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: widget.maxLines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: c.maxWidth);
      final long = tp.didExceedMaxLines;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.text, style: style, maxLines: _open ? null : widget.maxLines, overflow: _open ? null : TextOverflow.ellipsis),
        if (long)
          GestureDetector(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_open ? 'See less' : 'See more',
                  style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700, fontSize: 13.5)),
            ),
          ),
      ]);
    });
  }
}

/// Home / dashboard banner with the newest (or pinned) post → opens the Posts feed.
class LatestPostBanner extends StatelessWidget {
  final Post post;
  final VoidCallback onTap;
  const LatestPostBanner(this.post, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = post.title == null ? post.text : '${post.title} — ${post.text}';
    return Bouncy(
      child: Card(
        color: Color.alphaBlend(cs.secondary.withValues(alpha: 0.10), cs.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: cs.secondary.withValues(alpha: 0.4)),
        ),
        child: InkWell(
          key: const ValueKey('latest-post-banner'),
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AppAvatar(name: post.coordinator.name, photo: post.coordinator.photo, size: AvatarSize.s),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                      child: Text(post.coordinator.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    ),
                    const SizedBox(width: 4),
                    const VerifiedBadge(size: 14),
                  ]),
                  Text('${post.pinned ? 'Pinned post' : 'New post'} · ${timeAgo(post.createdAt)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5)),
                  const SizedBox(height: 6),
                  Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.4)),
                  const SizedBox(height: 6),
                  Text('See all posts', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ]),
              ),
              Icon(Icons.dynamic_feed_rounded, color: cs.secondary),
            ]),
          ),
        ),
      ),
    );
  }
}

// =============================================================
//  REACTIONS SHEET
// =============================================================
Future<void> showReactionsSheet(BuildContext context, Post post) => showAppSheet(
      context,
      builder: (ctx) => _ReactionsList(post),
    );

class _ReactionsList extends StatefulWidget {
  final Post post;
  const _ReactionsList(this.post);

  @override
  State<_ReactionsList> createState() => _ReactionsListState();
}

class _ReactionsListState extends State<_ReactionsList> {
  late Future<List<PostReaction>> _future = Repo.reactions(widget.post.id);
  String? _filter;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SheetHeader(title: 'Reactions', icon: Icons.emoji_emotions_outlined),
      FutureBuilder<List<PostReaction>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text('${snap.error}', textAlign: TextAlign.center),
                TextButton(onPressed: () => setState(() => _future = Repo.reactions(widget.post.id)), child: const Text('Try again')),
              ]),
            );
          }
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
          final all = snap.data!;
          final list = _filter == null ? all : all.where((r) => r.type == _filter).toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(label: Text('All ${all.length}'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
              for (final t in Reactions.all)
                if (all.any((r) => r.type == t))
                  ChoiceChip(
                    avatar: ReactionIcon(t, size: 18),
                    label: Text('${all.where((r) => r.type == t).length}'),
                    selected: _filter == t,
                    onSelected: (_) => setState(() => _filter = t),
                  ),
            ]),
            const SizedBox(height: 8),
            if (list.isEmpty) const EmptyState(inline: true, icon: Icons.emoji_emotions_outlined, message: 'No reactions yet.'),
            for (final r in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Stack(clipBehavior: Clip.none, children: [
                  AppAvatar(name: r.user.name, photo: r.user.photo, size: AvatarSize.s),
                  Positioned(right: -4, bottom: -4, child: ReactionIcon(r.type, size: 18)),
                ]),
                title: Row(children: [
                  Flexible(child: Text(r.user.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (r.user.verified) const Padding(padding: EdgeInsets.only(left: 4), child: VerifiedBadge(size: 14)),
                ]),
                subtitle: Text(roleLabel(r.user.type)),
              ),
          ]);
        },
      ),
    ]);
  }
}

// =============================================================
//  COMMENTS SHEET
// =============================================================
/// Comments of a post: list + input at the bottom; edit own, delete own (post owner: any).
/// [onCount] reports the new comment count to the card.
Future<void> showCommentsSheet(BuildContext context, Post post, {ValueChanged<int>? onCount}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SizedBox(height: MediaQuery.sizeOf(ctx).height * 0.8, child: CommentsPanel(post: post, onCount: onCount)),
    ),
  );
}

class CommentsPanel extends StatefulWidget {
  final Post post;
  final ValueChanged<int>? onCount;
  const CommentsPanel({super.key, required this.post, this.onCount});

  @override
  State<CommentsPanel> createState() => _CommentsPanelState();
}

class _CommentsPanelState extends State<CommentsPanel> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  List<PostComment>? _items;
  Object? _error;
  bool _sending = false;
  PostComment? _editing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final l = await Repo.comments(widget.post.id);
      if (!mounted) return;
      setState(() {
        _items = l;
      });
      widget.onCount?.call(l.length);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
        });
      }
    }
  }

  void _startEdit(PostComment c) {
    setState(() => _editing = c);
    _input.text = c.text;
    _focus.requestFocus();
  }

  void _cancelEdit() {
    setState(() => _editing = null);
    _input.clear();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final editing = _editing;
      if (editing != null) {
        final (c, _) = await Repo.updateComment(editing.id, text);
        if (!mounted) return;
        setState(() {
          _items = [for (final x in _items ?? <PostComment>[]) x.id == c.id ? c : x];
          _editing = null;
        });
        showMsg(context, 'Comment updated');
      } else {
        final (c, _) = await Repo.addComment(widget.post.id, text);
        if (!mounted) return;
        setState(() {
          _items = [...?_items, c];
        });
        widget.onCount?.call(_items!.length);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(_scroll.position.maxScrollExtent, duration: 300.ms, curve: Curves.easeOut);
          }
        });
      }
      _input.clear();
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(PostComment c) async {
    final ok = await confirm(context, 'Delete comment?', 'This comment will be removed.',
        destructive: true, confirmLabel: 'Delete', icon: Icons.delete_outline_rounded);
    if (!ok || !mounted) return;
    final done = await runAction(context, () => Repo.deleteComment(c.id));
    if (!done || !mounted) return;
    setState(() {
      _items = _items?.where((x) => x.id != c.id).toList();
      if (_editing?.id == c.id) _cancelEdit();
    });
    widget.onCount?.call(_items?.length ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final me = context.watch<AuthProvider>().user;
    Widget body;
    if (_error != null) {
      body = ErrorState(message: '$_error', onRetry: _load);
    } else if (_items == null) {
      body = const ListSkeleton(count: 3);
    } else if (_items!.isEmpty) {
      body = const EmptyState(icon: Icons.mode_comment_outlined, title: 'No comments yet', message: 'Be the first to comment.');
    } else {
      body = ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        itemCount: _items!.length,
        itemBuilder: (_, i) => _CommentTile(
          _items![i],
          onEdit: _startEdit,
          onDelete: _delete,
          openProfile: (id) {
            Navigator.pop(context);
            openCoordinatorProfile(context, id);
          },
        ),
      );
    }
    return Column(children: [
      const SizedBox(height: 8),
      Container(width: 40, height: 4, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(2))),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
        child: Row(children: [
          Icon(Icons.mode_comment_outlined, color: cs.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(_items == null ? 'Comments' : 'Comments (${_items!.length})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
        ]),
      ),
      const Divider(height: 1),
      Expanded(child: body),
      const Divider(height: 1),
      if (_editing != null)
        Container(
          color: cs.secondaryContainer.withValues(alpha: 0.4),
          padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
          child: Row(children: [
            Icon(Icons.edit_outlined, size: 16, color: cs.onSurfaceVariant),
            const SizedBox(width: 6),
            const Expanded(child: Text('Editing your comment', style: TextStyle(fontSize: 12.5))),
            TextButton(onPressed: _cancelEdit, child: const Text('Cancel')),
          ]),
        ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (me != null) AppAvatar(name: me.name, photo: me.photo, size: AvatarSize.s),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey('comment-input'),
                controller: _input,
                focusNode: _focus,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Write a comment…',
                  counterText: '',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              key: const ValueKey('comment-send'),
              tooltip: _editing != null ? 'Save' : 'Send',
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_editing != null ? Icons.check_rounded : Icons.send_rounded),
            ),
          ]),
        ),
      ),
    ]);
  }
}

class _CommentTile extends StatelessWidget {
  final PostComment c;
  final ValueChanged<PostComment> onEdit;
  final ValueChanged<PostComment> onDelete;
  final ValueChanged<int> openProfile;
  const _CommentTile(this.c, {required this.onEdit, required this.onDelete, required this.openProfile});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final meta = TextStyle(color: cs.onSurfaceVariant, fontSize: 12);
    final tap = c.user.isCoordinator ? () => openProfile(c.user.id) : null;
    Widget link(String label, VoidCallback onTap, {Color? color}) => InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(label, style: TextStyle(color: color ?? cs.onSurfaceVariant, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppAvatar(name: c.user.name, photo: c.user.photo, size: AvatarSize.s, onTap: tap),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
              decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: GestureDetector(
                      onTap: tap,
                      child: Text(c.user.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                  ),
                  if (c.user.verified) const Padding(padding: EdgeInsets.only(left: 4), child: VerifiedBadge(size: 14)),
                ]),
                const SizedBox(height: 2),
                Text(c.text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
              ]),
            ),
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 2, children: [
              Padding(padding: const EdgeInsets.only(left: 8, right: 4), child: Text(timeAgo(c.createdAt), style: meta)),
              if (c.edited) Text('Edited', style: meta),
              if (c.canEdit) link('Edit', () => onEdit(c)),
              if (c.canDelete) link('Delete', () => onDelete(c), color: cs.error),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// =============================================================
//  PAGINATED FEED
// =============================================================
/// Posts list with pull-to-refresh, skeleton, empty / error states and
/// infinite scroll. Re-fetches by itself after any write (DataSync / AutoRefresh).
class PostFeed extends StatefulWidget {
  /// Only this coordinator's posts (public profile).
  final int? coordinatorId;

  /// Scrolls with the posts (composer card, profile header).
  final Widget? header;
  final Widget empty;

  /// Extra work for pull-to-refresh (e.g. the profile header).
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;

  /// Space around each post card (the header is not padded).
  final EdgeInsets postMargin;

  const PostFeed({
    super.key,
    this.coordinatorId,
    this.header,
    this.empty = const EmptyState(inline: true, icon: Icons.dynamic_feed_outlined, title: 'No posts yet', message: 'Posts from the placement agency will appear here.'),
    this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 96),
    this.postMargin = EdgeInsets.zero,
  });

  @override
  State<PostFeed> createState() => _PostFeedState();
}

class _PostFeedState extends State<PostFeed> with AutoRefresh {
  static const _per = 10;
  List<Post>? _items;
  Object? _error;
  bool _hasMore = false;
  bool _loadingMore = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    reloadData();
  }

  /// Re-fetches everything already loaded (one request, max 50) so the scroll position is kept.
  @override
  Future<void> reloadData() async {
    final per = math.min(50, math.max(_per, _items?.length ?? 0));
    setState(() {
      _loading = true;
    });
    try {
      final page = await Repo.posts(perPage: per, coordinatorId: widget.coordinatorId);
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _hasMore = page.hasMore;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_items == null) _error = e;
        _loading = false;
      });
      if (_items != null) showMsg(context, '$e', error: true);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _items == null) return;
    setState(() => _loadingMore = true);
    try {
      final next = (_items!.length ~/ _per) + 1;
      final page = await Repo.posts(page: next, perPage: _per, coordinatorId: widget.coordinatorId);
      if (!mounted) return;
      final ids = _items!.map((p) => p.id).toSet();
      setState(() {
        _items = [..._items!, ...page.items.where((p) => !ids.contains(p.id))];
        _hasMore = page.hasMore;
      });
    } catch (e) {
      if (mounted) showMsg(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _pull() async {
    await Future.wait([refresh(), if (widget.onRefresh != null) widget.onRefresh!()]);
  }

  void _replace(Post p) {
    final l = _items;
    if (l == null) return;
    final i = l.indexWhere((x) => x.id == p.id);
    if (i >= 0) l[i] = p;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final children = <Widget>[
      if (widget.header != null) widget.header!,
      if (_error != null && items == null)
        SizedBox(height: 420, child: ErrorState(message: '$_error', onRetry: refresh))
      else if (items == null)
        ...List.generate(2, (_) => Padding(padding: widget.postMargin.add(const EdgeInsets.only(bottom: 12)), child: const _PostSkeleton()))
      else if (items.isEmpty)
        widget.empty
      else
        for (final (i, p) in items.indexed)
          Padding(
            padding: widget.postMargin.add(const EdgeInsets.only(bottom: 12)),
            child: PostCard(
              p,
              key: ValueKey('post-card-${p.id}'),
              openProfileOnTap: widget.coordinatorId == null,
              onChanged: _replace,
              onDeleted: () => setState(() => _items = _items?.where((x) => x.id != p.id).toList()),
            ).staggered(i),
          ),
      if (_loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
      if (items != null && items.isNotEmpty && !_hasMore && items.length > 3)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text("You're all caught up", textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
        ),
    ];
    return RefreshIndicator(
      onRefresh: _pull,
      child: Stack(children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 500) _loadMore();
            return false;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: widget.padding,
            children: children,
          ),
        ),
        if (_loading && items != null)
          const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2)),
      ]),
    );
  }
}

class _PostSkeleton extends StatelessWidget {
  const _PostSkeleton();

  @override
  Widget build(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Shimmer(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                SkeletonBox(width: 44, height: 44, radius: 22),
                SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SkeletonBox(width: 140),
                  SizedBox(height: 6),
                  SkeletonBox(width: 80, height: 10),
                ])),
              ]),
              SizedBox(height: 14),
              SkeletonBox(),
              SizedBox(height: 6),
              SkeletonBox(width: 220),
              SizedBox(height: 14),
              SkeletonBox(height: 140, radius: 14),
            ]),
          ),
        ),
      );
}
