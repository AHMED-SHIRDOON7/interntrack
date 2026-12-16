import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/file_pick.dart';
import '../../utils/open_file.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';

/// CV upload (PDF via file_picker, multipart to the API) + open / download the current CV.
class CvScreen extends StatefulWidget {
  const CvScreen({super.key});

  @override
  State<CvScreen> createState() => _CvScreenState();
}

class _CvScreenState extends State<CvScreen> {
  bool _uploading = false;

  Future<void> _upload() async {
    PickedFile? f;
    try {
      f = await FilePick.pdf();
    } catch (e) {
      if (mounted) showMsg(context, 'Could not pick the file: $e', error: true);
      return;
    }
    if (f == null || !mounted) return;
    if (!f.name.toLowerCase().endsWith('.pdf')) {
      showMsg(context, 'Please choose a PDF file.', error: true);
      return;
    }
    setState(() => _uploading = true);
    final path = f.path;
    await runAction(context, () => context.read<AuthProvider>().uploadCv(path));
    if (mounted) setState(() => _uploading = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = context.watch<AuthProvider>().user?.student;
    final cv = s?.cvFile;
    return Scaffold(
      appBar: AppBar(title: const Text('My CV')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                    child: Container(
                      key: ValueKey(cv),
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: (cv == null ? cs.secondary : cs.primary).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(cv == null ? Icons.upload_file_rounded : Icons.picture_as_pdf_rounded,
                          size: 52, color: cv == null ? cs.secondary : cs.primary),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(cv == null ? 'No CV uploaded yet' : fileLabel(cv, fallback: 'My CV.pdf'),
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    cv == null ? 'Upload your CV (PDF) so companies can see it.' : 'Companies can view this CV when you apply.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  LoadingButton(
                    label: cv == null ? 'Choose and upload PDF' : 'Replace CV',
                    icon: Icons.upload_rounded,
                    loading: _uploading,
                    onPressed: _upload,
                  ),
                  if (cv != null) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => openFileUrl(context, s?.cvUrl, what: 'CV'),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Open / download CV'),
                    ),
                  ],
                ],
              ),
            ),
          ).animate().fadeIn().slideY(begin: 0.05),
          if (s != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    ProgressRing(percent: s.profileCompletion, size: 60, stroke: 6),
                    const SizedBox(width: 14),
                    const Expanded(child: Text('Profile completion — adding a CV raises your percentage.', style: TextStyle(fontSize: 13))),
                  ],
                ),
              ),
            ).staggered(1),
          const SectionHeader('Tips for a strong CV', icon: Icons.tips_and_updates_outlined),
          for (final (i, t) in const [
            'Keep it to one or two pages, clearly written.',
            'Include your education, GPA and key skills.',
            'Add projects you have built and relevant links.',
            'PDF only — name the file after yourself.',
          ].indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: cs.primary.withValues(alpha: 0.12),
                child: Text('${i + 1}', style: TextStyle(color: cs.primary, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              title: Text(t, style: const TextStyle(fontSize: 13.5)),
            ).staggered(i + 2),
        ],
      ),
    );
  }
}
