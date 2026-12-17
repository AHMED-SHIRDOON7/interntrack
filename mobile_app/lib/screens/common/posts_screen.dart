import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/data_sync.dart';
import '../../services/repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/photo_pick.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';
import '../../widgets/post_widgets.dart';

/// Facebook-style Posts feed (the former Announcements). Students see posts for
/// everyone + students, companies everyone + companies, coordinators all.
/// Pinned first, then newest. Coordinators publish from the composer card / "New post".
class PostsScreen extends StatelessWidget {
  const PostsScreen({super.key});

  static Future<void> openForm(BuildContext context, [Post? post]) =>
      Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => PostFormScreen(post: post)));

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final coordinator = user?.isCoordinator ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Posts')),
      floatingActionButton: coordinator
          ? FloatingActionButton.extended(
              onPressed: () => openForm(context),
              icon: const Icon(Icons.edit_square),
              label: const Text('New post'),
            ).animate().scale(delay: 300.ms, duration: 400.ms, curve: Curves.easeOutBack)
          : null,
      body: PostFeed(
        header: coordinator && user != null ? _Composer(user) : null,
        empty: EmptyState(
          inline: true,
          icon: Icons.dynamic_feed_outlined,
          title: 'No posts yet',
          message: coordinator
              ? 'Share the first update with students and companies.'
              : 'Posts from ${AppConfig.agencyName} will appear here. Follow a coordinator to get notified.',
        ),
      ),
    );
  }
}

/// "What's new?" card at the top of the coordinator's feed.
class _Composer extends StatelessWidget {
  final AppUser user;
  const _Composer(this.user);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => PostsScreen.openForm(context),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              AppAvatar(name: user.name, photo: user.photo),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text('Share an update…',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.photo_library_outlined, color: cs.primary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One post (opened from a notification).
class PostDetailScreen extends StatefulWidget {
  final int postId;
  const PostDetailScreen({super.key, required this.postId});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> with AutoRefresh {
  late Future<Post> _future = Repo.post(widget.postId);

  @override
  Future<void> reloadData() async {
    final f = Repo.post(widget.postId);
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post')),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<Post>(
          future: _future,
          onRetry: refresh,
          loading: const DetailSkeleton(),
          builder: (p) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            children: [
              PostCard(p, onDeleted: () => Navigator.maybePop(context)),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostsScreen())),
                  icon: const Icon(Icons.dynamic_feed_outlined),
                  label: const Text('See all posts'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Create / edit a post (coordinator who owns it). Pops with true when saved.
class PostFormScreen extends StatefulWidget {
  final Post? post;
  const PostFormScreen({super.key, this.post});

  @override
  State<PostFormScreen> createState() => _PostFormScreenState();
}

class _PostFormScreenState extends State<PostFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: widget.post?.text);
  late final _title = TextEditingController(text: widget.post?.title);
  late String _audience = widget.post?.audience ?? 'all';
  late bool _pinned = widget.post?.pinned ?? false;
  bool _saving = false;

  /// New local image, or [_removeImage] = delete the current one.
  String? _imagePath;
  bool _removeImage = false;

  bool get _editing => widget.post != null;
  bool get _hasImage => _imagePath != null || (widget.post?.image != null && !_removeImage);

  @override
  void dispose() {
    _text.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final a = await PhotoPick.chooseAction(context,
        title: 'Post image', subtitle: 'Optional · max 5 MB', canRemove: _hasImage, removeLabel: 'Remove image');
    if (a == null) return;
    if (a == PhotoAction.remove) {
      setState(() {
        _imagePath = null;
        _removeImage = true;
      });
      return;
    }
    final p = await PhotoPick.pick(a == PhotoAction.camera ? ImageSource.camera : ImageSource.gallery);
    if (p != null) {
      setState(() {
        _imagePath = p;
        _removeImage = false;
      });
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      int id;
      String msg;
      if (_editing) {
        id = widget.post!.id;
        final (_, m) = await Repo.updatePost(id,
            text: _text.text.trim(), title: _title.text.trim(), audience: _audience, pinned: _pinned);
        msg = m;
      } else {
        final (p, m) = await Repo.createPost(
            text: _text.text.trim(), title: _title.text.trim(), audience: _audience, pinned: _pinned);
        id = p.id;
        msg = m;
      }
      try {
        if (_imagePath != null) {
          await Repo.uploadPostImage(id, _imagePath!);
        } else if (_removeImage && widget.post?.image != null) {
          await Repo.deletePostImage(id);
        }
      } catch (e) {
        msg = '$msg, but the image failed: $e';
      }
      return msg;
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit post' : 'Create post')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            if (user != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  AppAvatar(name: user.name, photo: user.photo),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(
                          child: Text(user.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 4),
                        const VerifiedBadge(size: 15),
                      ]),
                      const SizedBox(height: 4),
                      Pill(audienceLabel(_audience), icon: audienceIcon(_audience)),
                    ]),
                  ),
                ]),
              ),
            FormSection(
              title: 'Post',
              icon: Icons.edit_note_rounded,
              children: [
                AppField(
                  controller: _text,
                  label: "What's new?",
                  required: true,
                  maxLines: 7,
                  hint: 'Share news, a workshop, a deadline…',
                  validator: (v) => V.minLength(v, 2, 'Post'),
                ),
                AppField(
                  controller: _title,
                  label: 'Headline (optional)',
                  icon: Icons.title_rounded,
                  maxLength: 150,
                ),
              ],
            ),
            const SizedBox(height: 12),
            FormSection(
              title: 'Image (optional)',
              icon: Icons.image_outlined,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pickImage,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 160,
                      width: double.infinity,
                      child: _imagePath != null
                          ? Image.file(File(_imagePath!), fit: BoxFit.cover)
                          : (widget.post?.image != null && !_removeImage)
                              ? AppImage(widget.post!.image)
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainer,
                                    border: Border.all(color: cs.outlineVariant),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Icon(Icons.add_photo_alternate_outlined, size: 40, color: cs.primary),
                                    const SizedBox(height: 6),
                                    Text('Add a photo', style: TextStyle(color: cs.onSurfaceVariant)),
                                  ]),
                                ),
                    ),
                  ),
                ),
                if (_hasImage)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Change or remove'),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
            const SizedBox(height: 12),
            FormSection(
              title: 'Audience',
              icon: Icons.groups_outlined,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('Everyone')),
                    ButtonSegment(value: 'students', label: Text('Students')),
                    ButtonSegment(value: 'companies', label: Text('Companies')),
                  ],
                  selected: {_audience},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _audience = s.first),
                ),
                const SizedBox(height: 8),
                Text(
                  switch (_audience) {
                    'students' => 'Only students will see it. Your student followers get a notification.',
                    'companies' => 'Only companies will see it. Your company followers get a notification.',
                    _ => 'Students and companies will see it. Your followers get a notification.',
                  },
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _pinned,
                  onChanged: (v) => setState(() => _pinned = v),
                  secondary: Icon(_pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, color: _pinned ? cs.secondary : null),
                  title: const Text('Pin to top'),
                  subtitle: const Text('Pinned posts are shown first.'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            LoadingButton(
              label: _editing ? 'Save changes' : 'Post',
              icon: _editing ? Icons.save_rounded : Icons.send_rounded,
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
