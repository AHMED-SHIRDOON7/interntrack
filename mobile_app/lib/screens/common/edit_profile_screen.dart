import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../providers/auth_provider.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/form_widgets.dart';

/// Edit profile — fields depend on the role (PUT /profile).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String? _gender;
  DateTime? _dob;
  int? _level;
  String? _industry;
  List<String> _skills = [];
  bool _saving = false;

  TextEditingController c(String k) => _c.putIfAbsent(k, TextEditingController.new);

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthProvider>().user!;
    final s = u.student, co = u.company, k = u.coordinator;
    if (s != null) {
      c('full_name').text = s.fullName;
      c('phone').text = s.phone ?? '';
      c('institution').text = s.institution ?? '';
      c('faculty').text = s.faculty ?? '';
      c('department').text = s.department ?? '';
      c('gpa').text = s.gpa?.toString() ?? '';
      c('bio').text = s.bio ?? '';
      c('address').text = s.address ?? '';
      _dob = parseDate(s.dateOfBirth);
      _gender = s.gender;
      _level = s.level;
      _skills = [...s.skills];
    } else if (co != null) {
      c('company_name').text = co.companyName;
      c('contact_person').text = co.contactPerson ?? '';
      c('phone').text = co.phone ?? '';
      c('address').text = co.address ?? '';
      c('website').text = co.website ?? '';
      c('description').text = co.description ?? '';
      _industry = kIndustries.contains(co.industry) ? co.industry : (co.industry == null ? null : 'Other');
    } else if (k != null) {
      c('full_name').text = k.fullName;
      c('phone').text = k.phone ?? '';
      c('position').text = k.position ?? '';
      c('bio').text = k.bio ?? '';
    }
  }

  @override
  void dispose() {
    for (final x in _c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final u = context.read<AuthProvider>().user!;
    final data = <String, dynamic>{for (final e in _c.entries) e.key: e.value.text.trim()};
    if (u.isStudent) {
      data['gender'] = _gender;
      data['level'] = _level;
      data['skills'] = _skills.join(',');
      data['date_of_birth'] = _dob == null ? '' : apiDate(_dob!);
    }
    if (u.isCompany) data['industry'] = _industry;
    setState(() => _saving = true);
    final ok = await runAction(context, () => context.read<AuthProvider>().updateProfile(data));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final u = context.read<AuthProvider>().user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (u.isStudent) ..._student(),
            if (u.isCompany) ..._company(),
            if (u.isCoordinator) ..._coordinator(),
            const SizedBox(height: 8),
            LoadingButton(label: 'Save', icon: Icons.save_rounded, loading: _saving, onPressed: _save),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  List<Widget> _student() => [
        FormSection(title: 'Personal information', icon: Icons.person_outline_rounded, children: [
          AppField(controller: c('full_name'), label: 'Full name', icon: Icons.badge_outlined, required: true),
          AppField(controller: c('phone'), label: 'Phone', icon: Icons.phone_outlined, keyboard: TextInputType.phone,
              validator: V.phone, required: true),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'male', label: Text('Male'), icon: Icon(Icons.male_rounded)),
                ButtonSegment(value: 'female', label: Text('Female'), icon: Icon(Icons.female_rounded)),
              ],
              emptySelectionAllowed: true,
              selected: {if (_gender != null) _gender!},
              onSelectionChanged: (s) => setState(() => _gender = s.isEmpty ? null : s.first),
            ),
          ),
          const SizedBox(height: 14),
          PickerField(
            label: 'Date of birth',
            value: _dob == null ? null : fmtDate(apiDate(_dob!)),
            icon: Icons.cake_outlined,
            onTap: () async {
              final now = DateTime.now();
              final d = await showDatePicker(
                context: context,
                initialDate: _dob ?? DateTime(now.year - 20),
                firstDate: DateTime(now.year - 70),
                lastDate: DateTime(now.year - 14),
                helpText: 'Date of birth',
              );
              if (d != null) setState(() => _dob = d);
            },
          ),
          AppField(controller: c('address'), label: 'Address', icon: Icons.home_outlined),
        ]),
        FormSection(title: 'Education', icon: Icons.school_outlined, children: [
          SuggestField(controller: c('institution'), label: 'Institution', icon: Icons.account_balance_outlined,
              options: kInstitutions, validator: (v) => V.required(v, 'Institution')),
          AppField(controller: c('faculty'), label: 'Faculty', icon: Icons.domain_outlined),
          AppField(controller: c('department'), label: 'Department', icon: Icons.menu_book_outlined, required: true),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DropdownButtonFormField<int>(
              initialValue: _level,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Year of study', prefixIcon: Icon(Icons.stairs_outlined)),
              items: [for (var l = 1; l <= 6; l++) DropdownMenuItem(value: l, child: Text('Year $l'))],
              onChanged: (v) => setState(() => _level = v),
            ),
          ),
          AppField(controller: c('gpa'), label: 'GPA (0 – 4)', icon: Icons.grade_outlined,
              keyboard: const TextInputType.numberWithOptions(decimal: true), validator: V.gpa),
        ]),
        FormSection(title: 'Skills & Bio', icon: Icons.psychology_outlined, children: [
          SkillsInput(skills: _skills, onChanged: (s) => setState(() => _skills = s)),
          const SizedBox(height: 14),
          AppField(controller: c('bio'), label: 'Bio', icon: Icons.notes_rounded, maxLines: 4, maxLength: 300),
        ]),
      ];

  List<Widget> _company() => [
        FormSection(title: 'Company', icon: Icons.business_outlined, children: [
          AppField(controller: c('company_name'), label: 'Company name', icon: Icons.business_rounded, required: true),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DropdownButtonFormField<String>(
              initialValue: _industry,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Industry', prefixIcon: Icon(Icons.category_outlined)),
              items: [for (final i in kIndustries) DropdownMenuItem(value: i, child: Text(i, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _industry = v),
            ),
          ),
          AppField(controller: c('description'), label: 'Description', icon: Icons.notes_rounded, maxLines: 4, maxLength: 400),
        ]),
        FormSection(title: 'Contact', icon: Icons.contact_phone_outlined, children: [
          AppField(controller: c('contact_person'), label: 'Contact person', icon: Icons.person_outline_rounded, required: true),
          AppField(controller: c('phone'), label: 'Phone', icon: Icons.phone_outlined, keyboard: TextInputType.phone,
              validator: V.phone, required: true),
          AppField(controller: c('address'), label: 'Address', icon: Icons.place_outlined, required: true),
          AppField(controller: c('website'), label: 'Website', icon: Icons.language_rounded, validator: V.url),
        ]),
      ];

  List<Widget> _coordinator() => [
        FormSection(title: 'Information', icon: Icons.person_outline_rounded, children: [
          AppField(controller: c('full_name'), label: 'Full name', icon: Icons.badge_outlined, required: true),
          AppField(controller: c('phone'), label: 'Phone', icon: Icons.phone_outlined, keyboard: TextInputType.phone,
              validator: V.phone, required: true),
          AppField(controller: c('position'), label: 'Position', icon: Icons.work_outline_rounded),
        ]),
        FormSection(title: 'Public profile', icon: Icons.public_rounded, children: [
          AppField(
            controller: c('bio'),
            label: 'Bio',
            icon: Icons.info_outline_rounded,
            maxLines: 4,
            maxLength: 1000,
            hint: 'What do you post about? Shown on your public profile.',
          ),
        ]),
      ];
}
