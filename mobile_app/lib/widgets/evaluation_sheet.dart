import 'package:flutter/material.dart';

import '../models/models.dart';
import '../utils/ui.dart';
import 'common.dart';

/// Company evaluation form: 5 criteria sliders (1–5), recommendation and comments.
/// Prefilled when editing. Returns the request body for POST /placements/{id}/evaluate.
Future<Map<String, dynamic>?> showEvaluationSheet(BuildContext context, Placement p) =>
    showAppSheet<Map<String, dynamic>>(context, builder: (_) => _EvaluationSheet(p: p));

class _EvaluationSheet extends StatefulWidget {
  final Placement p;
  const _EvaluationSheet({required this.p});

  @override
  State<_EvaluationSheet> createState() => _EvaluationSheetState();
}

class _EvaluationSheetState extends State<_EvaluationSheet> {
  static const _keys = ['punctuality', 'teamwork', 'technical_skills', 'communication', 'attitude'];
  static const _icons = [
    Icons.alarm_on_rounded,
    Icons.groups_rounded,
    Icons.build_circle_outlined,
    Icons.forum_outlined,
    Icons.sentiment_satisfied_alt_rounded,
  ];
  static const _words = ['', 'Poor', 'Fair', 'Good', 'Very good', 'Excellent'];

  late final Map<String, int> _scores = {for (final k in _keys) k: widget.p.evaluation?.criteria[k] ?? 4};
  late String _rec = widget.p.evaluation?.recommendation ?? 'recommended';
  late final _comments = TextEditingController(text: widget.p.evaluation?.comments);

  @override
  void dispose() {
    _comments.dispose();
    super.dispose();
  }

  double get _overall => _scores.values.fold(0, (a, b) => a + b) / _keys.length / 5 * 100;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final editing = widget.p.evaluation != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: editing ? 'Update evaluation' : 'Evaluate intern',
          subtitle: '${widget.p.studentName} · ${widget.p.internshipTitle}',
          icon: Icons.star_rate_rounded,
        ),
        Row(children: [
          ProgressRing(percent: _overall.round(), size: 64, stroke: 7, caption: 'overall'),
          const SizedBox(width: 14),
          Expanded(
            child: Text('Rate each criterion from 1 (poor) to 5 (excellent). The overall score is the average.',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          ),
        ]),
        const SizedBox(height: 10),
        for (var i = 0; i < _keys.length; i++) ...[
          Row(children: [
            Icon(_icons[i], size: 20, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(criterionLabel(_keys[i]), style: const TextStyle(fontWeight: FontWeight.w600))),
            Text('${_scores[_keys[i]]} · ${_words[_scores[_keys[i]]!]}',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ]),
          Slider(
            value: _scores[_keys[i]]!.toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: '${_scores[_keys[i]]}',
            onChanged: (v) => setState(() => _scores[_keys[i]] = v.round()),
          ),
        ],
        const Text('Recommendation', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in const ['highly_recommended', 'recommended', 'not_recommended'])
            ChoiceChip(
              label: Text(recommendationLabel(r)),
              selected: _rec == r,
              onSelected: (_) => setState(() => _rec = r),
            ),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: _comments,
          maxLines: 3,
          minLines: 2,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Comments (optional)', alignLabelWithHint: true),
        ),
        const SizedBox(height: 4),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, {
            ..._scores,
            'recommendation': _rec,
            'comments': _comments.text.trim(),
          }),
          icon: const Icon(Icons.save_rounded),
          label: Text(editing ? 'Update evaluation' : 'Save evaluation'),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
