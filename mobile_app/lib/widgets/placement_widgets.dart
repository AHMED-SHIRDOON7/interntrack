import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/repository.dart';
import '../utils/ui.dart';
import 'cards.dart';
import 'common.dart';

/// Placement in a list (coordinator monitor, company interns): student, internship,
/// status, progress bar and the "no report 7+ days" flag.
class PlacementCard extends StatelessWidget {
  final Placement p;
  final VoidCallback onTap;

  /// Company list: hide the company name (it is always the caller).
  final bool showCompany;
  const PlacementCard({super.key, required this.p, required this.onTap, this.showCompany = true});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = categoryColor(p.categoryColor);
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppAvatar(name: p.studentName, photo: p.studentPhoto, size: AvatarSize.m),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.studentName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(showCompany ? '${p.internshipTitle} · ${p.companyName}' : p.internshipTitle,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CategoryIconBox(icon: p.categoryIcon, color: p.categoryColor, size: 36),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  StatusChip(p.status, small: true),
                  if (p.inactive) Pill('No report for ${p.daysSinceLastReport} days', icon: Icons.notification_important_rounded, color: cs.secondary),
                  if (p.hasCertificate) Pill('Certificate', icon: Icons.workspace_premium_rounded, color: cs.secondary),
                  if (p.canIssueCertificate) Pill('Certificate ready', icon: Icons.pending_actions_rounded, color: cs.primary),
                ]),
                if (p.status == 'ongoing' || p.status == 'completed') ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: ProgressBar(p.progressPercent, color: accent)),
                    const SizedBox(width: 10),
                    Text('${p.progressPercent}%', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ]),
                ],
                const SizedBox(height: 8),
                Row(children: [
                  Icon(Icons.event_rounded, size: 14, color: cs.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text('${fmtDate(p.startDate)} – ${fmtDate(p.endDate)}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet: edit start/end date and workplace supervisor (PUT /placements/{id}).
/// Returns true when saved.
Future<bool> showEditPlacementSheet(BuildContext context, Placement p) async {
  final r = await showAppSheet<bool>(context, builder: (_) => _EditPlacementSheet(p: p));
  return r ?? false;
}

class _EditPlacementSheet extends StatefulWidget {
  final Placement p;
  const _EditPlacementSheet({required this.p});

  @override
  State<_EditPlacementSheet> createState() => _EditPlacementSheetState();
}

class _EditPlacementSheetState extends State<_EditPlacementSheet> {
  final _form = GlobalKey<FormState>();
  late final _supervisor = TextEditingController(text: widget.p.workplaceSupervisor);
  late DateTime? _start = parseDate(widget.p.startDate);
  late DateTime? _end = parseDate(widget.p.endDate);
  String? _dateError;
  bool _saving = false;

  @override
  void dispose() {
    _supervisor.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final initial = (start ? _start : _end) ?? (start ? now : (_start ?? now).add(Duration(days: 7 * widget.p.durationWeeks)));
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 3),
      helpText: start ? 'Start date' : 'End date',
    );
    if (d == null) return;
    setState(() {
      if (start) {
        _start = d;
      } else {
        _end = d;
      }
      _dateError = null;
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    if (_start != null && _end != null && !_end!.isAfter(_start!)) {
      setState(() => _dateError = 'End date must be after the start date');
      return;
    }
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => Repo.updatePlacement(
        widget.p.id,
        startDate: _start == null ? null : apiDate(_start!),
        endDate: _end == null ? null : apiDate(_end!),
        workplaceSupervisor: _supervisor.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final weeks = (_start != null && _end != null) ? (_end!.difference(_start!).inDays / 7).toStringAsFixed(1) : null;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: 'Edit placement', subtitle: '${widget.p.studentName} · ${widget.p.internshipTitle}', icon: Icons.edit_calendar_rounded),
          PickerField(
            label: 'Start date',
            value: _start == null ? null : fmtDate(apiDate(_start!)),
            icon: Icons.play_circle_outline_rounded,
            onTap: () => _pick(true),
          ),
          PickerField(
            label: 'End date',
            value: _end == null ? null : fmtDate(apiDate(_end!)),
            icon: Icons.flag_outlined,
            onTap: () => _pick(false),
            errorText: _dateError,
          ),
          if (weeks != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('About $weeks weeks (planned: ${widget.p.durationWeeks} weeks)',
                  style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          AppField(
            controller: _supervisor,
            label: 'Workplace supervisor',
            icon: Icons.supervisor_account_rounded,
            hint: 'e.g. Eng. Abdikarim Hassan',
            maxLength: 120,
            validator: (v) => (v ?? '').trim().isNotEmpty && v!.trim().length < 3 ? 'Enter the full name' : null,
          ),
          const SizedBox(height: 4),
          LoadingButton(label: 'Save changes', icon: Icons.save_rounded, loading: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
