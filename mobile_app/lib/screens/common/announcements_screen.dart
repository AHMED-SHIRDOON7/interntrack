import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../utils/photo_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';
import '../../services/data_sync.dart';

/// Announcements, filtered by audience on the server (students: all + students,
/// companies: all + companies) and sorted pinned first, then newest.
/// The coordinator manages them here: create, edit, pin / unpin, delete.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> with AutoRefresh {
  late Future<List<Announcement>> _future = Repo.announcements();

  @override
  Future<void> reloadData() async {
    final f = Repo.announcements();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _openForm([Announcement? a]) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AnnouncementFormScreen(announcement: a)));
    if (saved == true) refresh();
  }

  Future<void> _togglePin(Announcement a) async {
    if (await runAction(context, () => Repo.updateAnnouncement(a.id, isPinned: !a.isPinned))) refresh();
  }

  Future<void> _delete(Announcement a) async {
    final ok = await confirm(context, 'Delete announcement?', '"${a.title}" will be removed for everyone.',
        destructive: true, confirmLabel: 'Delete', icon: Icons.delete_forever_rounded);
    if (!ok || !mounted) return;
    if (await runAction(context, () => Repo.deleteAnnouncement(a.id))) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final coordinator = context.watch<AuthProvider>().user?.isCoordinator ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Announcements')),
      floatingActionButton: coordinator
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New'),
            ).animate().scale(delay: 300.ms, duration: 400.ms, curve: Curves.easeOutBack)
          : null,
      body: RefreshIndicator(
        onRefresh: refresh,
        child: FutureView<List<Announcement>>(
          future: _future,
          onRetry: refresh,
          builder: (list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: Icons.campaign_outlined,
                title: 'No announcements',
                message: coordinator
                    ? 'Post the first announcement for students and companies.'
                    : 'The coordinator has not posted any announcements yet.',
                action: coordinator
                    ? FilledButton.icon(
                        onPressed: () => _openForm(), icon: const Icon(Icons.add_rounded), label: const Text('New announcement'))
                    : null,
              );
            }
            return ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 16, 16, coordinator ? 96 : 16),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final a = list[i];
                return AnnouncementCard(
                  a,
                  onTap: coordinator ? () => _openForm(a) : null,
                  trailing: coordinator
                      ? PopupMenuButton<String>(
                          tooltip: 'Actions',
                          onSelected: (v) => switch (v) {
                            'edit' => _openForm(a),
                            'pin' => _togglePin(a),
                            _ => _delete(a),
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                                value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
                            PopupMenuItem(
                              value: 'pin',
                              child: ListTile(
                                leading: Icon(a.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
                                title: Text(a.isPinned ? 'Unpin' : 'Pin to top'),
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: ListTile(
                                leading: Icon(Icons.delete_outline_rounded, color: Theme.of(context).colorScheme.error),
                                title: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                              ),
                            ),
                          ],
                        )
                      : null,
                ).staggered(i);
              },
            );
          },
        ),
      ),
    );
  }
}

class AnnouncementCard extends StatelessWidget {
  final Announcement a;
  final Widget? trailing;
  final VoidCallback? onTap;
  const AnnouncementCard(this.a, {super.key, this.trailing, this.onTap});

  static String audienceLabel(String a) => switch (a) {
        'students' => 'Students',
        'companies' => 'Companies',
        _ => 'Everyone',
      };

  static IconData audienceIcon(String a) => switch (a) {
        'students' => Icons.school_outlined,
        'companies' => Icons.business_outlined,
        _ => Icons.groups_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final card = Card(
      shape: a.isPinned
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.secondary.withValues(alpha: 0.7), width: 1.4))
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration:
                        BoxDecoration(color: cs.secondary.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                    child: Icon(a.isPinned ? Icons.push_pin_rounded : Icons.campaign_rounded, color: cs.secondary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.coordinatorName ?? 'Coordinator',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text('${timeAgo(a.createdAt)}${a.isEdited ? ' · edited' : ''}',
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5)),
                      ],
                    ),
                  ),
                  if (trailing != null) trailing! else const SizedBox(width: 8),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (a.isPinned) Pill('Pinned', icon: Icons.push_pin_rounded, color: cs.secondary),
                Pill(audienceLabel(a.audience), icon: audienceIcon(a.audience)),
              ]),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(a.body, style: TextStyle(color: cs.onSurfaceVariant, height: 1.45, fontSize: 13.5)),
                    if (a.image != null) ...[
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => showImageViewer(context, a.image!, title: a.title),
                        child: AppImage(a.image, height: 170, width: double.infinity, radius: BorderRadius.circular(14)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return onTap == null ? card : Bouncy(child: card);
  }
}

/// Create / edit an announcement (coordinator). Pops with true when saved.
class AnnouncementFormScreen extends StatefulWidget {
  final Announcement? announcement;
  const AnnouncementFormScreen({super.key, this.announcement});

  @override
  State<AnnouncementFormScreen> createState() => _AnnouncementFormScreenState();
}

class _AnnouncementFormScreenState extends State<AnnouncementFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.announcement?.title);
  late final _body = TextEditingController(text: widget.announcement?.body);
  late String _audience = widget.announcement?.audience ?? 'all';
  late bool _pinned = widget.announcement?.isPinned ?? false;
  bool _saving = false;

  /// New local image, or [_removeImage] = delete the current one.
  String? _imagePath;
  bool _removeImage = false;

  Future<void> _pickImage() async {
    final has = _imagePath != null || (widget.announcement?.image != null && !_removeImage);
    final a = await PhotoPick.chooseAction(context,
        title: 'Announcement image', subtitle: 'Optional banner · max 5 MB', canRemove: has, removeLabel: 'Remove image');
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

  bool get _editing => widget.announcement != null;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      int id;
      String msg;
      if (_editing) {
        id = widget.announcement!.id;
        msg = await Repo.updateAnnouncement(id,
            title: _title.text.trim(), body: _body.text.trim(), audience: _audience, isPinned: _pinned);
      } else {
        final (a, m) = await Repo.createAnnouncement(
            title: _title.text.trim(), body: _body.text.trim(), audience: _audience, isPinned: _pinned);
        id = a.id;
        msg = m;
      }
      try {
        if (_imagePath != null) {
          await Repo.uploadAnnouncementImage(id, _imagePath!);
        } else if (_removeImage && widget.announcement?.image != null) {
          await Repo.deleteAnnouncementImage(id);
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
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit announcement' : 'New announcement')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            FormSection(
              title: 'Message',
              icon: Icons.campaign_outlined,
              children: [
                AppField(
                  controller: _title,
                  label: 'Title',
                  icon: Icons.title_rounded,
                  required: true,
                  maxLength: 150,
                  validator: (v) => V.minLength(v, 3, 'Title'),
                ),
                AppField(
                  controller: _body,
                  label: 'Message',
                  required: true,
                  maxLines: 6,
                  hint: 'What do students or companies need to know?',
                  validator: (v) => V.minLength(v, 10, 'Message'),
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
                      height: 150,
                      width: double.infinity,
                      child: _imagePath != null
                          ? Image.file(File(_imagePath!), fit: BoxFit.cover)
                          : (widget.announcement?.image != null && !_removeImage)
                              ? AppImage(widget.announcement!.image)
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainer,
                                    border: Border.all(color: cs.outlineVariant),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    Icon(Icons.add_photo_alternate_outlined, size: 40, color: cs.primary),
                                    const SizedBox(height: 6),
                                    Text('Add an image', style: TextStyle(color: cs.onSurfaceVariant)),
                                  ]),
                                ),
                    ),
                  ),
                ),
                if (_imagePath != null || (widget.announcement?.image != null && !_removeImage))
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
                    'students' => 'Only students will see it and get a notification.',
                    'companies' => 'Only companies will see it and get a notification.',
                    _ => 'Students and companies will see it and get a notification.',
                  },
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _pinned,
                  onChanged: (v) => setState(() => _pinned = v),
                  secondary:
                      Icon(_pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, color: _pinned ? cs.secondary : null),
                  title: const Text('Pin to top'),
                  subtitle: const Text('Pinned announcements are shown first.'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            LoadingButton(
              label: _editing ? 'Save changes' : 'Publish',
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
