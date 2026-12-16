import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/file_pick.dart';
import '../../utils/open_file.dart';
import '../../utils/photo_pick.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';

/// Add / edit a weekly progress report. Pops with true when saved.
class ReportFormScreen extends StatefulWidget {
  final Placement placement;
  final ProgressReport? report;
  const ReportFormScreen({super.key, required this.placement, this.report});

  @override
  State<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends State<ReportFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _tasks = TextEditingController(text: widget.report?.tasks);
  late final _skills = TextEditingController(text: widget.report?.skillsLearned);
  late final _challenges = TextEditingController(text: widget.report?.challenges);
  late final _hours = TextEditingController(text: widget.report == null ? '40' : '${widget.report!.hours}');
  late int? _week = widget.report?.weekNo ?? (widget.placement.freeWeeks.isEmpty ? null : widget.placement.freeWeeks.first);
  late DateTime _date = parseDate(widget.report?.reportDate) ?? DateUtils.dateOnly(DateTime.now());
  bool _saving = false;

  /// New attachment chosen on this screen (uploaded after the report is saved).
  String? _attachPath, _attachName;

  bool get _editing => widget.report != null;

  @override
  void dispose() {
    _tasks.dispose();
    _skills.dispose();
    _challenges.dispose();
    _hours.dispose();
    super.dispose();
  }

  List<int> get _weeks {
    final w = [...widget.placement.freeWeeks];
    if (_editing && !w.contains(widget.report!.weekNo)) w.add(widget.report!.weekNo);
    return w..sort();
  }

  Future<void> _pickDate() async {
    final start = parseDate(widget.placement.startDate) ?? DateTime.now().subtract(const Duration(days: 365));
    final today = DateUtils.dateOnly(DateTime.now());
    final first = start.isAfter(today) ? today : start;
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : (_date.isAfter(today) ? today : _date),
      firstDate: first,
      lastDate: today,
      helpText: 'Report date',
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickAttachment(String kind) async {
    try {
      if (kind == 'pdf') {
        final f = await FilePick.pdf();
        if (f != null) {
          setState(() {
            _attachPath = f.path;
            _attachName = f.name;
          });
        }
        return;
      }
      final path = await PhotoPick.pick(kind == 'camera' ? ImageSource.camera : ImageSource.gallery);
      if (path != null) {
        setState(() {
          _attachPath = path;
          _attachName = fileLabel(path, fallback: "Photo");
        });
      }
    } catch (e) {
      if (mounted) showMsg(context, 'Could not pick the file: $e', error: true);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final data = {
      'week_no': _week,
      'report_date': apiDate(_date),
      'tasks': _tasks.text.trim(),
      'skills_learned': _skills.text.trim(),
      'challenges': _challenges.text.trim(),
      'hours': int.parse(_hours.text.trim()),
    };
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      int id;
      String msg;
      if (_editing) {
        id = widget.report!.id;
        msg = await Repo.updateProgressReport(id, data);
      } else {
        final (rep, m) = await Repo.addProgressReport(widget.placement.id, data);
        id = rep.id;
        msg = m;
      }
      if (_attachPath != null) {
        try {
          await Repo.uploadReportAttachment(id, _attachPath!);
          msg = '$msg · attachment uploaded';
        } catch (e) {
          msg = '$msg, but the attachment failed: $e';
        }
      }
      return msg;
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit · Week ${r!.weekNo}' : 'New report')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (r?.status == 'needs_revision' && r?.companyComment != null)
              NoticeCard(
                secondary: true,
                icon: Icons.chat_rounded,
                title: 'The company requested a revision',
                message: r!.companyComment,
              ),
            FormSection(
              title: 'Week',
              icon: Icons.date_range_rounded,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: DropdownButtonFormField<int>(
                    initialValue: _week,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Week *', prefixIcon: Icon(Icons.view_week_outlined)),
                    items: [for (final w in _weeks) DropdownMenuItem(value: w, child: Text('Week $w'))],
                    onChanged: (v) => setState(() => _week = v),
                    validator: (v) => v == null ? 'Select the week' : null,
                  ),
                ),
                PickerField(label: 'Date *', value: fmtDate(apiDate(_date)), icon: Icons.event_rounded, onTap: _pickDate),
                AppField(
                  controller: _hours,
                  label: 'Hours worked',
                  icon: Icons.timer_outlined,
                  keyboard: TextInputType.number,
                  required: true,
                  validator: (v) => V.intRange(v, 1, 80, 'Hours'),
                ),
              ],
            ),
            FormSection(
              title: 'Report',
              icon: Icons.edit_note_rounded,
              children: [
                AppField(
                  controller: _tasks,
                  label: 'Tasks completed',
                  icon: Icons.task_alt_rounded,
                  maxLines: 6,
                  maxLength: 1500,
                  required: true,
                  hint: 'What did you work on this week? What were the results?',
                  validator: (v) => V.minLength(v, 20, 'Tasks'),
                ),
                AppField(controller: _skills, label: 'Skills learned', icon: Icons.lightbulb_outline_rounded, maxLines: 3),
                AppField(controller: _challenges, label: 'Challenges', icon: Icons.report_problem_outlined, maxLines: 3),
              ],
            ),
            FormSection(
              title: 'Attachment (optional)',
              icon: Icons.attach_file_rounded,
              children: [
                if (_attachPath != null || r?.attachment != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AttachmentPreview(
                      src: _attachPath ?? r!.attachment!,
                      name: _attachName ?? fileLabel(r?.attachment),
                      isNew: _attachPath != null,
                      onClear: _attachPath == null ? null : () => setState(() => _attachPath = _attachName = null),
                    ),
                  ),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(
                      onPressed: () => _pickAttachment('camera'),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Camera')),
                  OutlinedButton.icon(
                      onPressed: () => _pickAttachment('gallery'),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery')),
                  OutlinedButton.icon(
                      onPressed: () => _pickAttachment('pdf'), icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('PDF')),
                ]),
                const SizedBox(height: 8),
                Text('A photo of your work or a PDF document (max 5 MB images, 10 MB PDF).',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
              ],
            ),
            const SizedBox(height: 4),
            LoadingButton(
              label: _editing ? 'Save and resubmit' : 'Submit report',
              icon: Icons.send_rounded,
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

/// Thumbnail (photo) or PDF tile for a report attachment.
class _AttachmentPreview extends StatelessWidget {
  final String src, name;
  final bool isNew;
  final VoidCallback? onClear;
  const _AttachmentPreview({required this.src, required this.name, required this.isNew, this.onClear});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pdf = src.toLowerCase().endsWith('.pdf');
    return Container(
      decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(14)),
      padding: const EdgeInsets.all(8),
      child: Row(children: [
        SizedBox(
          width: 56,
          height: 56,
          child: pdf
              ? Icon(Icons.picture_as_pdf_rounded, color: cs.primary, size: 36)
              : AppImage(src, radius: BorderRadius.circular(10)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(isNew ? 'Will be uploaded when you save' : 'Current attachment',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ]),
        ),
        if (!isNew)
          IconButton(
            tooltip: 'Open',
            icon: const Icon(Icons.open_in_new_rounded),
            onPressed: () => pdf ? openFileUrl(context, src, what: 'attachment') : showImageViewer(context, src),
          ),
        if (onClear != null) IconButton(tooltip: 'Remove', icon: const Icon(Icons.close_rounded), onPressed: onClear),
      ]),
    );
  }
}
