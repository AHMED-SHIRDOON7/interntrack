import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/file_pick.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/form_widgets.dart';

/// Register Student — stepper: Account → Education → Skills & CV.
/// The account starts `pending` until the coordinator verifies it.
class RegisterStudentScreen extends StatefulWidget {
  const RegisterStudentScreen({super.key});

  @override
  State<RegisterStudentScreen> createState() => _RegisterStudentScreenState();
}

class _RegisterStudentScreenState extends State<RegisterStudentScreen> {
  static const _steps = ['Account', 'Education', 'Skills & CV'];
  final _forms = List.generate(3, (_) => GlobalKey<FormState>());
  int _step = 0;
  bool _loading = false;

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _institution = TextEditingController();
  final _faculty = TextEditingController();
  final _department = TextEditingController();
  final _gpa = TextEditingController();
  final _bio = TextEditingController();
  String? _gender;
  bool _genderError = false;
  int? _level;
  List<String> _skills = [];
  String? _cv; // file name shown
  String? _cvPath; // local path uploaded after registration

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm, _institution, _faculty, _department, _gpa, _bio]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _validateStep() {
    final ok = _forms[_step].currentState?.validate() ?? false;
    if (_step == 0) {
      setState(() => _genderError = _gender == null);
      return ok && _gender != null;
    }
    return ok;
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_validateStep()) return;
    if (_step < _steps.length - 1) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    final auth = context.read<AuthProvider>();
    try {
      final msg = await auth.register('student', {
        'full_name': _name.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'password': _password.text,
        'gender': _gender,
        'institution': _institution.text.trim(),
        'faculty': _faculty.text.trim(),
        'department': _department.text.trim(),
        'level': _level,
        'gpa': _gpa.text.trim(),
        'skills': _skills.join(','),
        'bio': _bio.text.trim(),
      });
      if (_cvPath != null) {
        try {
          await auth.uploadCv(_cvPath!);
        } catch (e) {
          showMsg(null, 'Registered, but the CV upload failed: $e. Upload it again from "My CV".', error: true);
        }
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      showMsg(null, msg);
    } on ApiException catch (e) {
      if (mounted) {
        showMsg(context, e.message, error: true);
        if (e.statusCode == 409) setState(() => _step = 0); // email already used
      }
    } catch (e) {
      if (mounted) showMsg(context, 'Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickCv() async {
    try {
      final f = await FilePick.pdf();
      if (f != null && mounted) {
        setState(() {
          _cv = f.name;
          _cvPath = f.path;
        });
      }
    } catch (e) {
      if (mounted) showMsg(context, 'Could not pick the file: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StepperScaffold(
      title: 'Register · Student',
      steps: _steps,
      current: _step,
      loading: _loading,
      finishLabel: 'Register',
      onBack: () => setState(() => _step--),
      onNext: _next,
      body: Form(key: _forms[_step], child: [_account, _education, _skillsStep][_step]()),
    );
  }

  Widget _account() {
    final cs = Theme.of(context).colorScheme;
    return FormSection(
      title: 'Account information',
      icon: Icons.person_outline_rounded,
      children: [
        AppField(controller: _name, label: 'Full name', icon: Icons.badge_outlined, required: true,
            validator: (v) => V.minLength(v, 3, 'Name')),
        AppField(controller: _email, label: 'Email', icon: Icons.alternate_email_rounded, keyboard: TextInputType.emailAddress,
            required: true, validator: V.email),
        AppField(controller: _phone, label: 'Phone', icon: Icons.phone_outlined, keyboard: TextInputType.phone,
            required: true, validator: V.phone, hint: '+252 61 ...'),
        Text('Gender *', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'male', label: Text('Male'), icon: Icon(Icons.male_rounded)),
              ButtonSegment(value: 'female', label: Text('Female'), icon: Icon(Icons.female_rounded)),
            ],
            emptySelectionAllowed: true,
            selected: {if (_gender != null) _gender!},
            onSelectionChanged: (s) => setState(() {
              _gender = s.isEmpty ? null : s.first;
              _genderError = false;
            }),
          ),
        ),
        if (_genderError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 12),
            child: Text('Select your gender', style: TextStyle(color: cs.error, fontSize: 12)),
          ),
        const SizedBox(height: 16),
        PasswordField(controller: _password),
        PasswordField(
          controller: _confirm,
          label: 'Confirm password',
          validator: V.confirm(() => _password.text),
        ),
      ],
    );
  }

  Widget _education() {
    return FormSection(
      title: 'Education',
      icon: Icons.school_outlined,
      children: [
        SuggestField(
          controller: _institution,
          label: 'Institution',
          icon: Icons.account_balance_outlined,
          options: kInstitutions,
          validator: (v) => V.required(v, 'Institution'),
        ),
        AppField(controller: _faculty, label: 'Faculty', icon: Icons.domain_outlined),
        AppField(controller: _department, label: 'Department', icon: Icons.menu_book_outlined, required: true),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: DropdownButtonFormField<int>(
            initialValue: _level,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Year of study *', prefixIcon: Icon(Icons.stairs_outlined)),
            items: [for (var l = 1; l <= 6; l++) DropdownMenuItem(value: l, child: Text('Year $l'))],
            onChanged: (v) => setState(() => _level = v),
            validator: (v) => v == null ? 'Select your year' : null,
          ),
        ),
        AppField(
          controller: _gpa,
          label: 'GPA (0 – 4)',
          icon: Icons.grade_outlined,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          validator: V.gpa,
          helper: 'Optional — e.g. 3.4',
        ),
      ],
    );
  }

  Widget _skillsStep() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        FormSection(
          title: 'Skills',
          icon: Icons.psychology_outlined,
          children: [
            SkillsInput(skills: _skills, onChanged: (s) => setState(() => _skills = s)),
            const SizedBox(height: 14),
            AppField(controller: _bio, label: 'About you (Bio)', icon: Icons.notes_rounded, maxLines: 4, maxLength: 300),
          ],
        ),
        FormSection(
          title: 'CV (PDF)',
          icon: Icons.description_outlined,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(_cv == null ? Icons.upload_file_rounded : Icons.picture_as_pdf_rounded,
                  color: _cv == null ? cs.onSurfaceVariant : cs.primary, size: 32),
              title: Text(_cv ?? 'No CV selected', maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: const Text('Optional — you can add it later'),
              trailing: _cv == null
                  ? null
                  : IconButton(tooltip: 'Remove', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _cv = _cvPath = null)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickCv,
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(_cv == null ? 'Choose PDF' : 'Change PDF'),
            ),
            const SizedBox(height: 14),
          ],
        ),
        const NoticeCard(
          icon: Icons.verified_user_outlined,
          title: 'Verification',
          message: 'Your account will stay "Pending" until the coordinator verifies it. '
              'You can sign in, but you cannot apply until you are verified.',
        ),
      ],
    );
  }
}
