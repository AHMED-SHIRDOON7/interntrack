import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/photo_pick.dart';
import '../../utils/ui.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';

/// Create or edit a vacancy (internship): category picker with icons, cover image,
/// work type, slots, duration, deadline and start date. Pops with `true` when saved.
class VacancyFormScreen extends StatefulWidget {
  final Internship? initial;
  const VacancyFormScreen({super.key, this.initial});

  @override
  State<VacancyFormScreen> createState() => _VacancyFormScreenState();
}

class _VacancyFormScreenState extends State<VacancyFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Internship? _i = widget.initial;
  late final _title = TextEditingController(text: _i?.title);
  late final _description = TextEditingController(text: _i?.description);
  late final _requirements = TextEditingController(text: _i?.requirements);
  late final _location = TextEditingController(text: _i?.location);
  late final _slots = TextEditingController(text: '${_i?.slots ?? 1}');
  late final _weeks = TextEditingController(text: '${_i?.durationWeeks ?? 8}');
  late String _workType = _i?.workType ?? 'onsite';
  late DateTime? _deadline = parseDate(_i?.deadline);
  late DateTime? _start = parseDate(_i?.startDate);
  Category? _category;
  List<Category> _categories = [];
  bool _loadingCategories = true;

  /// New local cover file, or null. [_removeCover] = delete the current one.
  String? _coverPath;
  bool _removeCover = false;
  bool _saving = false;
  bool _submitted = false;

  bool get _editing => _i != null;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _loadingCategories = true);
    try {
      final list = await Repo.categories();
      if (!mounted) return;
      setState(() {
        _categories = list.where((c) => c.isActive || c.id == _i?.categoryId).toList();
        _category = list.where((c) => c.id == _i?.categoryId).firstOrNull;
      });
    } catch (e) {
      if (mounted) showMsg(context, 'Could not load categories: $e', error: true);
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _requirements, _location, _slots, _weeks]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCategory() async {
    if (_categories.isEmpty) {
      await _loadCategories();
      if (_categories.isEmpty || !mounted) return;
    }
    final c = await showAppSheet<Category>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          const SheetHeader(title: 'Choose a category', icon: Icons.category_rounded),
          Flexible(
            child: GridView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 120, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.95),
              itemCount: _categories.length,
              itemBuilder: (_, i) {
                final cat = _categories[i];
                final selected = cat.id == _category?.id;
                final color = categoryColor(cat.color);
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(ctx, cat),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: selected ? categoryTint(ctx, color) : null,
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: selected ? color : Theme.of(ctx).colorScheme.outlineVariant, width: selected ? 2 : 1),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      CategoryIconBox(icon: cat.icon, color: cat.color, size: 44),
                      const SizedBox(height: 6),
                      Text(cat.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (c != null) setState(() => _category = c);
  }

  Future<void> _pickCover() async {
    final hasCover = _coverPath != null || (_i?.coverImage != null && !_removeCover);
    final a = await PhotoPick.chooseAction(context,
        title: 'Cover image',
        subtitle: 'Shown on top of the vacancy · max 5 MB',
        canRemove: hasCover,
        removeLabel: 'Remove cover image');
    if (a == null) return;
    if (a == PhotoAction.remove) {
      setState(() {
        _coverPath = null;
        _removeCover = true;
      });
      return;
    }
    final p = await PhotoPick.pick(a == PhotoAction.camera ? ImageSource.camera : ImageSource.gallery);
    if (p != null) {
      setState(() {
        _coverPath = p;
        _removeCover = false;
      });
    }
  }

  Future<void> _pickDate({required bool deadline}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = deadline ? today : (_deadline ?? today);
    var initial = (deadline ? _deadline : _start) ?? first.add(Duration(days: deadline ? 21 : 7));
    if (initial.isBefore(first)) initial = first;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today.add(const Duration(days: 730)),
      helpText: deadline ? 'Application deadline' : 'Internship start date',
    );
    if (d == null) return;
    setState(() {
      if (deadline) {
        _deadline = d;
        if (_start != null && _start!.isBefore(d)) _start = null;
      } else {
        _start = d;
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    final valid = _form.currentState!.validate();
    if (!valid || _category == null || _deadline == null) {
      showMsg(context, 'Please complete the required fields', error: true);
      return;
    }
    final data = <String, dynamic>{
      'title': _title.text.trim(),
      'category_id': _category!.id,
      'description': _description.text.trim(),
      'requirements': _requirements.text.trim(),
      'location': _location.text.trim(),
      'work_type': _workType,
      'slots': int.parse(_slots.text.trim()),
      'duration_weeks': int.parse(_weeks.text.trim()),
      'deadline': apiDate(_deadline!),
      'start_date': _start == null ? '' : apiDate(_start!),
    };
    // an old deadline that was not changed is not re-validated (it may already be in the past)
    if (_editing && data['deadline'] == _i!.deadline) data.remove('deadline');
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      int id;
      String msg;
      if (_editing) {
        id = _i!.id;
        msg = await Repo.updateInternship(id, data);
      } else {
        final (created, m) = await Repo.createInternship(data);
        id = created.id;
        msg = m;
      }
      try {
        if (_coverPath != null) {
          await Repo.uploadInternshipCover(id, _coverPath!);
        } else if (_removeCover && _i?.coverImage != null) {
          await Repo.deleteInternshipCover(id);
        }
      } catch (e) {
        msg = '$msg, but the cover image failed: $e';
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
    final cat = _category;
    final catColor = cat == null ? cs.primary : categoryColor(cat.color);
    final existingCover = _removeCover ? null : _i?.coverImage;
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit vacancy' : 'Post a vacancy')),
      body: Form(
        key: _form,
        autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---------- cover ----------
            Bouncy(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _pickCover,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 150,
                    child: Stack(fit: StackFit.expand, children: [
                      if (_coverPath != null)
                        Image.file(File(_coverPath!), fit: BoxFit.cover)
                      else if (existingCover != null)
                        AppImage(existingCover)
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                                colors: [catColor, Color.alphaBlend(Colors.black.withValues(alpha: 0.35), catColor)]),
                          ),
                          child: Icon(cat == null ? Icons.image_outlined : categoryIcon(cat.icon),
                              size: 64, color: Colors.white.withValues(alpha: 0.35)),
                        ),
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Pill(
                          _coverPath != null || existingCover != null ? 'Change cover image' : 'Add cover image (optional)',
                          icon: Icons.photo_camera_outlined,
                          onGradient: true,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FormSection(title: 'Basic information', icon: Icons.work_outline_rounded, children: [
              AppField(
                  controller: _title,
                  label: 'Title',
                  icon: Icons.title_rounded,
                  required: true,
                  maxLength: 150,
                  validator: (v) => V.minLength(v, 5, 'Title')),
              PickerField(
                label: 'Category',
                value: _loadingCategories ? 'Loading…' : cat?.name,
                icon: cat == null ? Icons.category_outlined : categoryIcon(cat.icon),
                errorText: _submitted && cat == null ? 'Choose a category' : null,
                onTap: _pickCategory,
              ),
              AppField(
                  controller: _description,
                  label: 'Description',
                  icon: Icons.notes_rounded,
                  maxLines: 5,
                  maxLength: 2000,
                  required: true,
                  validator: (v) => V.minLength(v, 20, 'Description')),
              AppField(
                  controller: _requirements,
                  label: 'Requirements (optional)',
                  icon: Icons.checklist_rounded,
                  maxLines: 4,
                  maxLength: 1000,
                  hint: 'Skills, year of study, tools…'),
            ]),
            FormSection(title: 'Where & how', icon: Icons.place_outlined, children: [
              AppField(
                  controller: _location,
                  label: 'Location',
                  icon: Icons.location_on_outlined,
                  required: true,
                  hint: 'e.g. Mogadishu'),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'onsite', label: Text('On-site'), icon: Icon(Icons.apartment_rounded)),
                    ButtonSegment(value: 'remote', label: Text('Remote'), icon: Icon(Icons.wifi_rounded)),
                    ButtonSegment(value: 'hybrid', label: Text('Hybrid'), icon: Icon(Icons.sync_alt_rounded)),
                  ],
                  showSelectedIcon: false,
                  selected: {_workType},
                  onSelectionChanged: (s) => setState(() => _workType = s.first),
                ),
              ),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: AppField(
                      controller: _slots,
                      label: 'Slots',
                      icon: Icons.groups_outlined,
                      keyboard: TextInputType.number,
                      validator: (v) => V.intRange(v, 1, 100, 'Slots')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppField(
                      controller: _weeks,
                      label: 'Weeks',
                      icon: Icons.timelapse_rounded,
                      keyboard: TextInputType.number,
                      validator: (v) => V.intRange(v, 1, 52, 'Weeks')),
                ),
              ]),
            ]),
            FormSection(title: 'Dates', icon: Icons.event_rounded, children: [
              PickerField(
                label: 'Application deadline',
                value: _deadline == null ? null : fmtDate(apiDate(_deadline!)),
                icon: Icons.event_busy_outlined,
                errorText: _submitted && _deadline == null ? 'Choose the deadline' : null,
                onTap: () => _pickDate(deadline: true),
              ),
              PickerField(
                label: 'Start date (optional)',
                value: _start == null ? null : fmtDate(apiDate(_start!)),
                icon: Icons.play_circle_outline_rounded,
                onTap: () => _pickDate(deadline: false),
              ),
              if (_start != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _start = null),
                    icon: const Icon(Icons.clear_rounded, size: 18),
                    label: const Text('Clear start date'),
                  ),
                ),
              Text('The start date must be on or after the deadline.',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              const SizedBox(height: 6),
            ]),
            const SizedBox(height: 4),
            LoadingButton(
              label: _editing ? 'Save changes' : 'Publish vacancy',
              icon: _editing ? Icons.save_rounded : Icons.publish_rounded,
              loading: _saving,
              onPressed: _save,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
