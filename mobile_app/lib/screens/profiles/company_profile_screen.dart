import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../../widgets/profile_header.dart';
import '../student/internship_detail_screen.dart';
import '../../services/data_sync.dart';

/// Profile sections of a company (own profile and public company page).
List<Widget> companySections(BuildContext context, Company c, {bool showContact = true}) {
  final cs = Theme.of(context).colorScheme;
  return [
    if (c.description != null)
      ProfileSection(title: 'About', icon: Icons.info_outline_rounded, children: [
        Text(c.description!, style: TextStyle(color: cs.onSurfaceVariant, height: 1.45)),
      ]),
    ProfileSection(title: 'Company details', icon: Icons.business_outlined, children: [
      InfoRow(Icons.category_outlined, 'Industry', c.industry),
      InfoRow(Icons.person_outline_rounded, 'Contact person', c.contactPerson),
      InfoRow(Icons.place_outlined, 'Address', c.address),
      InfoRow(Icons.language_rounded, 'Website', c.website),
      if (showContact) ...[
        InfoRow(Icons.alternate_email_rounded, 'Email', c.email.isEmpty ? null : c.email),
        InfoRow(Icons.phone_outlined, 'Phone', c.phone),
      ],
    ]),
  ];
}

/// Company page: students reach it from an internship; the coordinator from Companies.
/// [actionsBuilder] adds management buttons (coordinator: Approve / Block).
class CompanyProfileScreen extends StatefulWidget {
  final int companyId;
  final Widget Function(BuildContext context, Company c, Future<void> Function() reload)? actionsBuilder;
  const CompanyProfileScreen({super.key, required this.companyId, this.actionsBuilder});

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen> with AutoRefresh {
  late Future<Company> _future = Repo.company(widget.companyId);

  @override
  Future<void> reloadData() async {
    final f = Repo.company(widget.companyId);
    setState(() {
      _future = f;
    });
    await f.catchError((_) => Company(id: 0, companyName: '', email: ''));
  }

  @override
  Widget build(BuildContext context) {
    return FutureView<Company>(
      future: _future,
      onRetry: refresh,
      scaffoldTitle: 'Company',
      loading: const DetailSkeleton(),
      builder: (c) {
        final children = <Widget>[
          if (widget.actionsBuilder != null) widget.actionsBuilder!(context, c, refresh),
          ...companySections(context, c),
          SectionHeader('Open internships (${c.internships.length})', icon: Icons.work_outline_rounded),
          if (c.internships.isEmpty)
            const EmptyState(inline: true, icon: Icons.work_off_outlined, message: 'No open internships at the moment.')
          else
            for (final i in c.internships)
              InternshipCard(
                internship: i,
                heroPrefix: 'company-${c.id}',
                onTap: () async {
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => InternshipDetailScreen(initial: i, heroTag: 'company-${c.id}-${i.id}')));
                  refresh();
                },
              ),
        ];
        return Scaffold(
          body: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ProfileHeader(
                  name: c.companyName,
                  role: Roles.company,
                  status: c.status == 'approved' ? null : c.status,
                  photo: c.logo,
                  coverPhoto: c.coverPhoto,
                  avatarIcon: Icons.business_rounded,
                  subtitle: [c.industry, c.address].whereType<String>().join(' · '),
                  badges: [if (c.status == 'approved') const Pill('Verified company', icon: Icons.verified_rounded)],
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
