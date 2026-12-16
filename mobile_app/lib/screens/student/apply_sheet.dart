import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import 'cv_screen.dart';

/// Apply sheet: cover letter (+ attach CV). Returns true when the application was sent.
Future<bool?> showApplySheet(BuildContext context, Internship i) =>
    showAppSheet<bool>(context, builder: (_) => _ApplySheet(internship: i));

class _ApplySheet extends StatefulWidget {
  final Internship internship;
  const _ApplySheet({required this.internship});

  @override
  State<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends State<_ApplySheet> {
  final _form = GlobalKey<FormState>();
  final _letter = TextEditingController();
  bool _attachCv = true;
  bool _sending = false;

  @override
  void dispose() {
    _letter.dispose();
    super.dispose();
  }

  Future<void> _send(bool hasCv) async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await Repo.apply(widget.internship.id, coverLetter: _letter.text.trim(), attachCv: hasCv && _attachCv);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message, error: true);
    } catch (e) {
      if (mounted) showMsg(context, 'Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final student = context.watch<AuthProvider>().user?.student;
    final cv = student?.cvFile;
    final i = widget.internship;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: 'Apply for this internship',
            subtitle: '${i.title} · ${i.companyName}',
            icon: categoryIcon(i.categoryIcon),
            color: categoryColor(i.categoryColor),
          ),
          AppField(
            controller: _letter,
            label: 'Cover letter',
            icon: Icons.edit_note_rounded,
            maxLines: 7,
            maxLength: 1000,
            hint: 'Introduce yourself: why do you want this opportunity, and what will you bring?',
            validator: (v) => V.minLength(v, 30, 'Cover letter'),
          ),
          // CV attachment
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: cv == null
                ? ListTile(
                    leading: Icon(Icons.upload_file_rounded, color: cs.secondary),
                    title: const Text('You have no CV'),
                    subtitle: const Text('Add a CV to strengthen your application'),
                    trailing: TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CvScreen())),
                      child: const Text('Upload'),
                    ),
                  )
                : SwitchListTile(
                    secondary: Icon(Icons.picture_as_pdf_rounded, color: cs.primary),
                    title: const Text('Attach my CV'),
                    subtitle: Text(cv, maxLines: 1, overflow: TextOverflow.ellipsis),
                    value: _attachCv,
                    onChanged: (v) => setState(() => _attachCv = v),
                  ),
          ),
          LoadingButton(label: 'Submit application', icon: Icons.send_rounded, loading: _sending, onPressed: () => _send(cv != null)),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
