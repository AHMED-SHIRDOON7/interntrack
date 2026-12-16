import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';
import '../../widgets/form_widgets.dart';

/// Register Company — stepper: Company → Contact → Account.
/// The company starts `pending` until the coordinator approves it.
class RegisterCompanyScreen extends StatefulWidget {
  const RegisterCompanyScreen({super.key});

  @override
  State<RegisterCompanyScreen> createState() => _RegisterCompanyScreenState();
}

class _RegisterCompanyScreenState extends State<RegisterCompanyScreen> {
  static const _steps = ['Company', 'Contact', 'Account'];
  final _forms = List.generate(3, (_) => GlobalKey<FormState>());
  int _step = 0;
  bool _loading = false;

  final _companyName = TextEditingController();
  final _description = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _website = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _industry;
  bool _agree = false;
  bool _agreeError = false;

  @override
  void dispose() {
    for (final c in [_companyName, _description, _contact, _phone, _address, _website, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    var ok = _forms[_step].currentState?.validate() ?? false;
    if (_step == 2) {
      setState(() => _agreeError = !_agree);
      ok = ok && _agree;
    }
    if (!ok) return;
    if (_step < _steps.length - 1) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final msg = await context.read<AuthProvider>().register('company', {
        'company_name': _companyName.text.trim(),
        'industry': _industry,
        'description': _description.text.trim(),
        'contact_person': _contact.text.trim(),
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'website': _website.text.trim(),
        'email': _email.text.trim(),
        'password': _password.text,
      });
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      showMsg(null, msg);
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.message, error: true);
    } catch (e) {
      if (mounted) showMsg(context, 'Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StepperScaffold(
      title: 'Register · Company',
      steps: _steps,
      current: _step,
      loading: _loading,
      finishLabel: 'Register',
      onBack: () => setState(() => _step--),
      onNext: _next,
      body: Form(key: _forms[_step], child: [_company, _contactStep, _account][_step]()),
    );
  }

  Widget _company() => FormSection(
        title: 'Company information',
        icon: Icons.business_outlined,
        children: [
          AppField(controller: _companyName, label: 'Company name', icon: Icons.business_rounded, required: true,
              validator: (v) => V.minLength(v, 3, 'Company name')),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: DropdownButtonFormField<String>(
              initialValue: _industry,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Industry *', prefixIcon: Icon(Icons.category_outlined)),
              items: [for (final i in kIndustries) DropdownMenuItem(value: i, child: Text(i, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _industry = v),
              validator: (v) => v == null ? 'Select an industry' : null,
            ),
          ),
          AppField(
            controller: _description,
            label: 'Short description',
            icon: Icons.notes_rounded,
            maxLines: 4,
            maxLength: 400,
            helper: 'What does your company do? (optional)',
          ),
        ],
      );

  Widget _contactStep() => FormSection(
        title: 'Contact',
        icon: Icons.contact_phone_outlined,
        children: [
          AppField(controller: _contact, label: 'Contact person', icon: Icons.person_outline_rounded,
              required: true),
          AppField(controller: _phone, label: 'Phone', icon: Icons.phone_outlined, keyboard: TextInputType.phone,
              required: true, validator: V.phone),
          AppField(controller: _address, label: 'Address', icon: Icons.place_outlined, required: true),
          AppField(controller: _website, label: 'Website', icon: Icons.language_rounded, keyboard: TextInputType.url,
              validator: V.url, hint: 'www.company.so'),
        ],
      );

  Widget _account() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        FormSection(
          title: 'Account',
          icon: Icons.lock_outline_rounded,
          children: [
            AppField(controller: _email, label: 'Company email', icon: Icons.alternate_email_rounded,
                keyboard: TextInputType.emailAddress, required: true, validator: V.email),
            PasswordField(controller: _password),
            PasswordField(controller: _confirm, label: 'Confirm password', validator: V.confirm(() => _password.text)),
            CheckboxListTile(
              value: _agree,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setState(() {
                _agree = v ?? false;
                _agreeError = false;
              }),
              title: const Text('I confirm that this information is correct and that our internships are for learning purposes.',
                  style: TextStyle(fontSize: 13)),
              subtitle: _agreeError ? Text('Please confirm', style: TextStyle(color: cs.error, fontSize: 12)) : null,
            ),
          ],
        ),
        const NoticeCard(
          icon: Icons.hourglass_top_rounded,
          secondary: true,
          title: 'Approval required',
          message: 'Your company will stay "Pending" until the coordinator approves it. After that you can post internships.',
        ),
      ],
    );
  }
}
