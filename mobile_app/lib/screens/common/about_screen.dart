import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../config.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget step(IconData icon, String title, String text) => ListTile(
          leading: CircleAvatar(backgroundColor: cs.primary.withValues(alpha: 0.12), child: Icon(icon, color: cs.primary, size: 20)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          subtitle: Text(text, style: const TextStyle(fontSize: 12.5)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GradientHeroCard(
            leading: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.work_history_rounded, color: AppColors.primary, size: 30),
            ).animate().rotate(begin: -0.1, duration: 600.ms, curve: Curves.elasticOut),
            subtitle: 'Version ${AppConfig.version}',
            title: AppConfig.appName,
            lines: const [AppConfig.projectTitle],
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  step(Icons.school_rounded, 'Student', 'Search, save and apply for internships; submit weekly progress reports; download the certificate.'),
                  step(Icons.business_rounded, 'Company', 'Post vacancies, review applications, schedule interviews, select and evaluate interns.'),
                  step(Icons.admin_panel_settings_rounded, 'Coordinator · ${AppConfig.agencyName}',
                      'Verify students and companies, approve placements, monitor progress, issue certificates.'),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Technology', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  const Wrap(spacing: 6, runSpacing: 6, children: [
                    Pill('Flutter (Mobile)', icon: Icons.phone_android_rounded),
                    Pill('PHP REST API', icon: Icons.api_rounded),
                    Pill('MySQL', icon: Icons.storage_rounded),
                  ]),
                  const SizedBox(height: 12),
                  Text('Graduation Project', style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: () => showLicensePage(context: context, applicationName: AppConfig.appName, applicationVersion: AppConfig.version),
              child: const Text('Open-source licenses'),
            ),
          ),
        ],
      ),
    );
  }
}
