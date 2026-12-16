import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';

/// Common universities (suggestions in the Institution field).
const kInstitutions = [
  'SIMAD University',
  'Mogadishu University',
  'Benadir University',
  'Jamhuriya University',
  'Somali National University',
  'City University',
  'Plasma University',
  'University of Hargeisa',
  'Amoud University',
  'Puntland State University',
];

const kIndustries = [
  'Information Technology',
  'Finance & Banking',
  'Health',
  'Engineering',
  'Telecom',
  'NGO & Social Work',
  'Media & Marketing',
  'Education',
  'Other',
];

/// Step indicator: numbered circles connected by lines, labels underneath.
class StepHeader extends StatelessWidget {
  final List<String> steps;
  final int current;
  const StepHeader({super.key, required this.steps, required this.current});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: i == 0
                          ? const SizedBox()
                          : AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 3,
                              color: i <= current ? cs.primary : cs.outlineVariant,
                            ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= current ? cs.primary : cs.surface,
                        border: Border.all(color: i <= current ? cs.primary : cs.outline, width: 2),
                      ),
                      child: i < current
                          ? Icon(Icons.check_rounded, size: 18, color: cs.onPrimary)
                          : Text('${i + 1}',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: i <= current ? cs.onPrimary : cs.onSurfaceVariant,
                              )),
                    ),
                    Expanded(
                      child: i == steps.length - 1
                          ? const SizedBox()
                          : AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              height: 3,
                              color: i < current ? cs.primary : cs.outlineVariant,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  steps[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                    color: i == current ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Scaffold for a multi-step form: header + animated step body + Back/Next bar.
class StepperScaffold extends StatelessWidget {
  final String title;
  final List<String> steps;
  final int current;
  final Widget body;
  final VoidCallback? onBack;
  final VoidCallback onNext;
  final bool loading;
  final String finishLabel;
  const StepperScaffold({
    super.key,
    required this.title,
    required this.steps,
    required this.current,
    required this.body,
    required this.onNext,
    this.onBack,
    this.loading = false,
    this.finishLabel = 'Finish',
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = current == steps.length - 1;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 12), child: StepHeader(steps: steps, current: current)),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(a), child: child),
              ),
              child: KeyedSubtree(
                key: ValueKey(current),
                child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), child: body),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: BoxDecoration(color: cs.surface, border: Border(top: BorderSide(color: cs.outlineVariant))),
              child: Row(
                children: [
                  if (current > 0)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: loading ? null : onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Back'),
                      ),
                    ),
                  if (current > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: loading ? null : onNext,
                      child: loading
                          ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: cs.primary))
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(child: Text(last ? finishLabel : 'Next', overflow: TextOverflow.ellipsis)),
                                const SizedBox(width: 6),
                                Icon(last ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 20),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chips input for skills (type + Enter / Add button, tap × to remove).
class SkillsInput extends StatefulWidget {
  final List<String> skills;
  final ValueChanged<List<String>> onChanged;
  const SkillsInput({super.key, required this.skills, required this.onChanged});

  @override
  State<SkillsInput> createState() => _SkillsInputState();
}

class _SkillsInputState extends State<SkillsInput> {
  final _c = TextEditingController();

  static const _suggestions = [
    'Communication', 'Teamwork', 'Excel', 'Flutter', 'Python', 'Customer Service', 'Writing', 'Research', //
  ];

  void _add(String s) {
    final v = s.trim().replaceAll(',', '');
    if (v.isEmpty) return;
    if (widget.skills.any((x) => x.toLowerCase() == v.toLowerCase())) {
      _c.clear();
      return;
    }
    widget.onChanged([...widget.skills, v]);
    _c.clear();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final suggestions = _suggestions.where((s) => !widget.skills.any((x) => x.toLowerCase() == s.toLowerCase())).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _c,
          textInputAction: TextInputAction.done,
          onSubmitted: _add,
          decoration: InputDecoration(
            labelText: 'Add a skill',
            prefixIcon: const Icon(Icons.psychology_outlined),
            suffixIcon: IconButton(tooltip: 'Add', icon: const Icon(Icons.add_circle_rounded), onPressed: () => _add(_c.text)),
          ),
        ),
        const SizedBox(height: 10),
        if (widget.skills.isEmpty)
          Text('No skills added yet', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in widget.skills)
                InputChip(
                  label: Text(s),
                  onDeleted: () => widget.onChanged(widget.skills.where((x) => x != s).toList()),
                  deleteIconColor: cs.onSurfaceVariant,
                ).animate().scale(duration: 250.ms, curve: Curves.easeOutBack),
            ],
          ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Suggestions:', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in suggestions.take(6))
                ActionChip(
                  avatar: Icon(Icons.add_rounded, size: 16, color: cs.primary),
                  label: Text(s),
                  onPressed: () => _add(s),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Text field with dropdown suggestions (free text still allowed).
class SuggestField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final List<String> options;
  final String? Function(String?)? validator;
  const SuggestField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    required this.options,
    this.validator,
  });

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: LayoutBuilder(
        builder: (context, c) => RawAutocomplete<String>(
          textEditingController: widget.controller,
          focusNode: _focus,
          optionsBuilder: (v) {
            final q = v.text.toLowerCase();
            return q.isEmpty ? options : options.where((o) => o.toLowerCase().contains(q));
          },
          fieldViewBuilder: (context, ctrl, focus, onSubmit) => TextFormField(
            controller: ctrl,
            focusNode: focus,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: widget.validator,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: widget.validator == null ? widget.label : '${widget.label} *',
              prefixIcon: Icon(widget.icon),
            ),
          ),
          optionsViewBuilder: (context, onSelected, opts) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(AppRadius.input),
              color: Theme.of(context).colorScheme.surface,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: 240, maxWidth: c.maxWidth),
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  children: [
                    for (final o in opts)
                      ListTile(dense: true, title: Text(o), onTap: () => onSelected(o)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
