import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/open_file.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/profile_header.dart';
import '../../services/data_sync.dart';

/// Profile sections of a student (own profile and public views).
List<Widget> studentSections(BuildContext context, Student s, {bool showContact = true, bool showCv = true}) {
  final cs = Theme.of(context).colorScheme;
  return [
    if (s.bio != null)
      ProfileSection(title: 'About', icon: Icons.info_outline_rounded, children: [
        Text(s.bio!, style: TextStyle(color: cs.onSurfaceVariant, height: 1.45)),
      ]),
    ProfileSection(title: 'Education', icon: Icons.school_outlined, children: [
      InfoRow(Icons.account_balance_outlined, 'Institution', s.institution),
      InfoRow(Icons.domain_outlined, 'Faculty', s.faculty),
      InfoRow(Icons.menu_book_outlined, 'Department', s.department),
      InfoRow(Icons.stairs_outlined, 'Year', s.level == null ? null : 'Year ${s.level}'),
      InfoRow(Icons.grade_outlined, 'GPA', s.gpa?.toStringAsFixed(2)),
    ]),
    ProfileSection(title: 'Skills', icon: Icons.psychology_outlined, children: [
      if (s.skills.isEmpty)
        Text('No skills added yet', style: TextStyle(color: cs.onSurfaceVariant))
      else
        Wrap(spacing: 6, runSpacing: 6, children: [for (final k in s.skills) Chip(label: Text(k))]),
    ]),
    if (showContact)
      ProfileSection(title: 'Contact', icon: Icons.contact_mail_outlined, children: [
        InfoRow(Icons.alternate_email_rounded, 'Email', s.email),
        InfoRow(Icons.phone_outlined, 'Phone', s.phone),
        InfoRow(Icons.wc_rounded, 'Gender', s.gender == null ? null : genderLabel(s.gender)),
        InfoRow(Icons.cake_outlined, 'Date of birth', s.dateOfBirth == null ? null : fmtDate(s.dateOfBirth)),
        InfoRow(Icons.home_outlined, 'Address', s.address),
      ]),
    if (showCv)
      Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Icon(s.cvFile == null ? Icons.description_outlined : Icons.picture_as_pdf_rounded,
              color: s.cvFile == null ? cs.onSurfaceVariant : cs.primary, size: 30),
          title: const Text('Curriculum vitae', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(s.cvFile == null ? 'No CV uploaded' : 'PDF · tap to open or download'),
          trailing: s.cvFile == null ? null : const Icon(Icons.open_in_new_rounded),
          onTap: s.cvFile == null ? null : () => openFileUrl(context, s.cvUrl, what: 'CV'),
        ),
      ),
  ];
}

/// Student profile seen by a company (own applicants) or the coordinator.
/// [actionsBuilder] adds management buttons (e.g. Verify / Block for the coordinator).
class StudentProfileScreen extends StatefulWidget {
  final int studentId;
  final Widget Function(BuildContext context, Student s, Future<void> Function() reload)? actionsBuilder;
  const StudentProfileScreen({super.key, required this.studentId, this.actionsBuilder});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> with AutoRefresh {
  late Future<Student> _future = Repo.studentProfile(widget.studentId);

  @override
  Future<void> reloadData() async {
    final f = Repo.studentProfile(widget.studentId);
    setState(() {
      _future = f;
    });
    await f.catchError((_) => Student(id: 0, fullName: '', email: ''));
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<Student>(
      future: _future,
      onRetry: refresh,
      scaffoldTitle: 'Student profile',
      loading: const DetailSkeleton(),
      builder: (s) {
        final children = [
          if (widget.actionsBuilder != null) widget.actionsBuilder!(context, s, refresh),
          ...studentSections(context, s),
        ];
        return Scaffold(
          body: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ProfileHeader(
                  name: s.fullName,
                  role: Roles.student,
                  status: s.status,
                  photo: s.photo,
                  coverPhoto: s.coverPhoto,
                  subtitle: [s.department, s.institution].whereType<String>().join(' · '),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  child: Column(children: [for (var i = 0; i < children.length; i++) children[i].staggered(i)]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
