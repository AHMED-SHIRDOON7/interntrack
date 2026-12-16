import 'package:flutter/material.dart';

import '../../services/repository.dart';
import '../../utils/ui.dart';
import '../../widgets/common.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runAction(context, () => Repo.changePassword(_current.text, _new.text));
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Change password')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FormSection(
              title: 'Password',
              icon: Icons.lock_reset_rounded,
              children: [
                PasswordField(controller: _current, label: 'Current password', validator: (v) => V.required(v, 'Current password')),
                PasswordField(
                  controller: _new,
                  label: 'New password',
                  validator: (v) => V.password(v) ?? (v == _current.text ? 'Must differ from the current one' : null),
                ),
                PasswordField(
                  controller: _confirm,
                  label: 'Confirm new password',
                  action: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  validator: V.confirm(() => _new.text),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LoadingButton(label: 'Change', icon: Icons.check_rounded, loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
