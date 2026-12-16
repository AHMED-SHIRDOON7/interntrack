import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/open_file.dart';
import '../../utils/ui.dart';
import '../../widgets/approval_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/profile_header.dart';
import '../placements/placement_detail_screen.dart';
import '../profiles/student_profile_screen.dart';
import '../../services/data_sync.dart';

/// One application seen by the company: applicant header (cover + photo), application
/// card, cover letter, student profile sections, CV, and the pipeline actions:
/// pending → Shortlist / Reject · shortlisted → Interview / Select / Reject ·
/// interview → Reschedule / Select / Reject · selected → placement (awaiting approval).
class ApplicationDetailScreen extends StatefulWidget {
  final int id;
  final Application? initial;
  const ApplicationDetailScreen({super.key, required this.id, this.initial});

  @override
  State<ApplicationDetailScreen> createState() => _ApplicationDetailScreenState();
}

class _ApplicationDetailScreenState extends State<ApplicationDetailScreen> with AutoRefresh {
  late Future<Application> _future = Repo.application(widget.id);
  bool _busy = false;

  @override
  Future<void> reloadData() async {
    final f = Repo.application(widget.id);
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _act(Future<String> Function() call) async {
    setState(() => _busy = true);
    final ok = await runAction(context, call);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) refresh();
  }

  Future<void> _shortlist(Application a) => _act(() => Repo.setApplicationStatus(a.id, 'shortlisted'));

  Future<void> _interview(Application a) async {
    final r = await showInterviewSheet(context, a);
    if (r == null || !mounted) return;
    await _act(() => Repo.setApplicationStatus(a.id, 'interview',
        interviewDate: r.date, interviewLocation: r.location, interviewNote: r.note.isEmpty ? null : r.note));
  }

  Future<void> _select(Application a) async {
    final ok = await confirm(
      context,
      'Select ${a.studentName ?? 'this applicant'}?',
      'A placement for "${a.internshipTitle}" will be created and sent to the coordinator for approval. '
          'The student\'s other open applications are withdrawn after approval.',
      confirmLabel: 'Select',
      icon: Icons.emoji_events_rounded,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final done = await runAction(context, () => Repo.setApplicationStatus(a.id, 'selected'));
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) {
      await showSuccess(context,
          title: 'Applicant selected',
          message: 'The placement is awaiting coordinator approval. You will be notified when it is approved.');
      refresh();
    }
  }

  Future<void> _reject(Application a) async {
    final note = await askNote(
      context,
      title: 'Reject application?',
      message: 'The student will be notified. You can add an optional note.',
      confirmLabel: 'Reject',
      required: false,
      destructive: true,
      hint: 'Reason (optional)',
      icon: Icons.cancel_outlined,
    );
    if (note == null || !mounted) return;
    await _act(() => Repo.setApplicationStatus(a.id, 'rejected', companyNote: note.isEmpty ? null : note));
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<Application>(
      future: _future,
      onRetry: refresh,
      scaffoldTitle: 'Applicant',
      loading: const DetailSkeleton(),
      builder: (a) {
        final cs = Theme.of(context).colorScheme;
        final s = a.student;
        final name = a.studentName ?? s?.fullName ?? 'Student';
        final cvUrl = s?.cvUrl ?? a.studentCvUrl;
        final hasCv = (s?.cvFile ?? a.studentCv) != null;
        final sections = <Widget>[
          // ---------- application ----------
          ProfileSection(
            title: 'Application',
            icon: Icons.assignment_outlined,
            trailing: StatusChip(a.status, small: true),
            children: [
              InfoRow(Icons.work_outline_rounded, 'Vacancy', a.internshipTitle),
              InfoRow(Icons.schedule_rounded, 'Applied', '${fmtDate(a.appliedAt)} · ${timeAgo(a.appliedAt)}'),
              if (a.status == 'interview' || a.interviewDate != null) ...[
                InfoRow(Icons.event_available_rounded, 'Interview', fmtDateTime(a.interviewDate), color: cs.secondary),
                InfoRow(Icons.place_outlined, 'Location / link', a.interviewLocation),
                if (a.interviewNote != null) InfoRow(Icons.sticky_note_2_outlined, 'Interview note', a.interviewNote),
              ],
              if (a.companyNote != null) InfoRow(Icons.chat_outlined, 'Your note', a.companyNote),
            ],
          ),
          if (a.placementId != null)
            NoticeCard(
              secondary: a.placementStatus == 'pending_approval',
              icon: a.placementStatus == 'pending_approval' ? Icons.pending_actions_rounded : Icons.badge_rounded,
              title: a.placementStatus == 'pending_approval'
                  ? 'Awaiting coordinator approval'
                  : 'Placement: ${statusLabel(a.placementStatus ?? '')}',
              message: 'Tap to open the placement.',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlacementDetailScreen(id: a.placementId!))),
            ),
          // ---------- cover letter ----------
          ProfileSection(title: 'Cover letter', icon: Icons.mail_outline_rounded, children: [
            Text(a.coverLetter.isEmpty ? 'No cover letter' : a.coverLetter,
                style: TextStyle(height: 1.5, color: cs.onSurfaceVariant)),
          ]),
          // ---------- CV ----------
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: Icon(hasCv ? Icons.picture_as_pdf_rounded : Icons.description_outlined,
                  color: hasCv ? cs.primary : cs.onSurfaceVariant, size: 30),
              title: Text(hasCv ? 'Open / download CV' : 'No CV uploaded', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                  a.attachCv ? 'Attached to this application' : (hasCv ? 'From the student profile' : 'The student has no CV')),
              trailing: hasCv ? const Icon(Icons.download_rounded) : null,
              onTap: hasCv ? () => openFileUrl(context, cvUrl, what: 'CV') : null,
            ),
          ),
          if (s != null) ...studentSections(context, s, showCv: false),
          OutlinedButton.icon(
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => StudentProfileScreen(studentId: a.studentId))),
            icon: const Icon(Icons.person_search_rounded),
            label: const Text('View full profile'),
          ),
        ];

        return Scaffold(
          body: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ProfileHeader(
                  name: name,
                  role: Roles.student,
                  photo: s?.photo ?? a.studentPhoto,
                  coverPhoto: s?.coverPhoto,
                  subtitle: [a.studentDepartment, a.studentInstitution].whereType<String>().join(' · '),
                  badges: [
                    StatusChip(a.status),
                    if (a.studentGpa != null) Pill('GPA ${a.studentGpa!.toStringAsFixed(2)}', icon: Icons.grade_outlined),
                  ],
                ),
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < sections.length; i++) sections[i].staggered(i)],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: _ActionBar(
            a: a,
            busy: _busy,
            onShortlist: () => _shortlist(a),
            onInterview: () => _interview(a),
            onSelect: () => _select(a),
            onReject: () => _reject(a),
          ),
        );
      },
    );
  }
}

class _ActionBar extends StatelessWidget {
  final Application a;
  final bool busy;
  final VoidCallback onShortlist, onInterview, onSelect, onReject;
  const _ActionBar({
    required this.a,
    required this.busy,
    required this.onShortlist,
    required this.onInterview,
    required this.onSelect,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!a.isOpen) {
      final text = switch (a.status) {
        'selected' => a.placementStatus == 'pending_approval'
            ? 'Selected · awaiting coordinator approval'
            : 'Selected · placement ${statusLabel(a.placementStatus ?? '').toLowerCase()}',
        'rejected' => 'This application was rejected',
        _ => 'The student withdrew this application',
      };
      return _bar(
          context,
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(statusIcon(a.status), color: statusColor(context, a.status), size: 20),
            const SizedBox(width: 8),
            Flexible(
                child: Text(text,
                    textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, color: cs.onSurfaceVariant))),
          ]));
    }
    final reject = IconButton.outlined(
      tooltip: 'Reject',
      style: IconButton.styleFrom(
        foregroundColor: cs.error,
        side: BorderSide(color: cs.error.withValues(alpha: 0.6)),
        minimumSize: const Size(50, 50),
      ),
      onPressed: busy ? null : onReject,
      icon: const Icon(Icons.close_rounded),
    );
    final buttons = switch (a.status) {
      'pending' => [
          Expanded(
            child: FilledButton.icon(
              onPressed: busy ? null : onShortlist,
              icon: const Icon(Icons.star_rounded, size: 18),
              label: const Text('Shortlist'),
            ),
          ),
        ],
      _ => [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: busy ? null : onInterview,
              icon: const Icon(Icons.event_rounded, size: 18),
              label: FittedBox(child: Text(a.status == 'interview' ? 'Reschedule' : 'Interview')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: busy ? null : onSelect,
              icon: const Icon(Icons.emoji_events_rounded, size: 18),
              label: const FittedBox(child: Text('Select')),
            ),
          ),
        ],
    };
    return _bar(context, Row(children: [reject, const SizedBox(width: 10), ...buttons]));
  }

  Widget _bar(BuildContext context, Widget child) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(color: cs.surface, border: Border(top: BorderSide(color: cs.outlineVariant))),
        child: child,
      ),
    );
  }
}

/// Result of the interview sheet: date "YYYY-MM-DD HH:MM:SS", location / link, note.
typedef InterviewInput = ({String date, String location, String note});

/// Schedule (or reschedule) an interview: date + time + location/link + note.
Future<InterviewInput?> showInterviewSheet(BuildContext context, Application a) {
  return showAppSheet<InterviewInput>(context, builder: (_) => _InterviewSheet(a: a));
}

class _InterviewSheet extends StatefulWidget {
  final Application a;
  const _InterviewSheet({required this.a});

  @override
  State<_InterviewSheet> createState() => _InterviewSheetState();
}

class _InterviewSheetState extends State<_InterviewSheet> {
  final _form = GlobalKey<FormState>();
  late DateTime? _date = parseDate(widget.a.interviewDate);
  late TimeOfDay? _time = _date == null ? const TimeOfDay(hour: 10, minute: 0) : TimeOfDay.fromDateTime(_date!);
  late final _location = TextEditingController(text: widget.a.interviewLocation);
  late final _note = TextEditingController(text: widget.a.interviewNote);
  String? _error;

  @override
  void dispose() {
    _location.dispose();
    _note.dispose();
    super.dispose();
  }

  DateTime? get _when =>
      _date == null || _time == null ? null : DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);

  String _two(int n) => n.toString().padLeft(2, '0');

  void _submit() {
    final w = _when;
    if (!_form.currentState!.validate()) return;
    if (w == null) return setState(() => _error = 'Choose the date and time');
    if (!w.isAfter(DateTime.now())) return setState(() => _error = 'The interview must be in the future');
    Navigator.pop<InterviewInput>(context, (
      date: '${apiDate(w)} ${_two(w.hour)}:${_two(w.minute)}:00',
      location: _location.text.trim(),
      note: _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: widget.a.status == 'interview' ? 'Reschedule interview' : 'Schedule interview',
            subtitle: '${widget.a.studentName ?? ''} · ${widget.a.internshipTitle}',
            icon: Icons.event_available_rounded,
          ),
          Row(children: [
            Expanded(
              child: PickerField(
                label: 'Date',
                value: _date == null ? null : fmtDate(apiDate(_date!)),
                icon: Icons.calendar_month_rounded,
                onTap: () async {
                  final today = DateTime(now.year, now.month, now.day);
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _date != null && !_date!.isBefore(today) ? _date! : today.add(const Duration(days: 1)),
                    firstDate: today,
                    lastDate: today.add(const Duration(days: 365)),
                    helpText: 'Interview date',
                  );
                  if (d != null) {
                    setState(() {
                      _date = d;
                      _error = null;
                    });
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PickerField(
                label: 'Time',
                value: _time?.format(context),
                icon: Icons.schedule_rounded,
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 10, minute: 0));
                  if (t != null) {
                    setState(() {
                      _time = t;
                      _error = null;
                    });
                  }
                },
              ),
            ),
          ]),
          AppField(
            controller: _location,
            label: 'Location or meeting link',
            icon: Icons.place_outlined,
            required: true,
            hint: 'e.g. Head office, 2nd floor · or a Meet / Zoom link',
          ),
          AppField(controller: _note, label: 'Note for the student (optional)', icon: Icons.sticky_note_2_outlined, maxLines: 3),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
            ),
          FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.send_rounded), label: const Text('Send invitation')),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
