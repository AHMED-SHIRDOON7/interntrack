import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../profiles/coordinator_profile_screen.dart';
import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../utils/photo_pick.dart';
import '../../widgets/approval_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/media.dart';
import '../../widgets/profile_header.dart';
import '../profiles/company_profile_screen.dart';
import '../profiles/student_profile_screen.dart';
import '../student/cv_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

/// Own profile for every role: Facebook-style header (cover + avatar, both changeable),
/// then the role's sections (student: completion, education, skills, CV).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _photo(BuildContext context, AppUser user) => PhotoPick.pickAndUpload(
        context,
        title: user.isCompany ? 'Company logo' : 'Profile photo',
        subtitle: 'JPG, PNG or WEBP · max 5 MB',
        current: user.photo,
        maxWidth: 1000,
        upload: (p) => context.read<AuthProvider>().uploadPhoto(p),
        remove: () => context.read<AuthProvider>().removePhoto(),
        onView: (src) => showImageViewer(context, src, title: user.name),
        removeLabel: user.isCompany ? 'Remove logo' : 'Remove photo',
      );

  Future<void> _cover(BuildContext context, AppUser user) => PhotoPick.pickAndUpload(
        context,
        title: 'Cover photo',
        subtitle: 'A wide picture looks best · max 5 MB',
        current: user.coverPhoto,
        upload: (p) => context.read<AuthProvider>().uploadCover(p),
        remove: () => context.read<AuthProvider>().removeCover(),
        onView: (src) => showImageViewer(context, src, title: 'Cover photo'),
        removeLabel: 'Remove cover photo',
      );

  void _edit(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen()));

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const Scaffold();
    final cs = Theme.of(context).colorScheme;
    final s = user.student;
    final c = user.company;
    final co = user.coordinator;

    final sections = <Widget>[
      // verification / approval status + placement approvals (GET /my/approvals)
      if (!user.isCoordinator) const MyApprovalsCard(),
      if (s != null) ...[
        if (s.profileCompletion < 100)
          NoticeCard(
            secondary: true,
            icon: Icons.trending_up_rounded,
            title: 'Your profile is ${s.profileCompletion}% complete',
            message: 'A complete profile increases your chances of being selected.',
            onTap: () => _edit(context),
          ),
        ...studentSections(context, s, showCv: false),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Icon(s.cvFile == null ? Icons.upload_file_rounded : Icons.picture_as_pdf_rounded,
                color: s.cvFile == null ? cs.secondary : cs.primary, size: 30),
            title: const Text('My CV', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(s.cvFile == null ? 'No CV uploaded' : 'PDF uploaded · tap to manage'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CvScreen())),
          ),
        ),
      ],
      if (c != null) ...companySections(context, c),
      if (co != null)
        ProfileSection(title: 'Coordinator', icon: Icons.admin_panel_settings_outlined, children: [
          InfoRow(Icons.work_outline_rounded, 'Position', co.position),
          InfoRow(Icons.alternate_email_rounded, 'Email', co.email),
          InfoRow(Icons.phone_outlined, 'Phone', co.phone),
          InfoRow(Icons.info_outline_rounded, 'Bio', co.bio),
        ]),
      if (co != null)
        Card(
          child: ListTile(
            leading: Icon(Icons.public_rounded, color: cs.primary),
            title: const Text('View public profile', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Followers, posts and bio as others see them'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => CoordinatorProfileScreen(coordinatorId: co.id))),
          ),
        ),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit profile'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _edit(context),
            ),
            const Divider(indent: 16, endIndent: 16),
            ListTile(
              leading: const Icon(Icons.lock_reset_rounded),
              title: const Text('Change password'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
            ),
          ],
        ),
      ),
    ];

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => auth.refresh().catchError((_) {}),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            ProfileHeader(
              name: user.name,
              role: user.role,
              status: user.status,
              photo: user.photo,
              coverPhoto: user.coverPhoto,
              subtitle: user.subtitle,
              avatarIcon: user.isCompany ? Icons.business_rounded : null,
              onChangePhoto: () => _photo(context, user),
              onChangeCover: () => _cover(context, user),
              trailing: OutlinedButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              child: Column(children: [for (var i = 0; i < sections.length; i++) sections[i].staggered(i)]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small helper used by other screens.
extension AppUserX on AppUser {
  String get subtitle => student?.institution ?? company?.industry ?? coordinator?.position ?? '';
}
