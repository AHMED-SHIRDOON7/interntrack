import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/ui.dart';
import '../../widgets/charts.dart';

/// Chart data from GET /reports/summary (coordinator Reports tab).
class SummaryCharts {
  final Map<String, dynamic> s;
  SummaryCharts(this.s);

  Map<String, dynamic> get totals => (s['totals'] as Map?)?.cast<String, dynamic>() ?? {};

  /// Placements by status — primary = ongoing, status colours for the rest (success / pending / error, grey).
  List<ChartItem> byStatus(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = context.tokens;
    final m = (s['by_status'] as Map?)?.cast<String, dynamic>() ?? {};
    Color color(String k) => switch (k) {
          'ongoing' => cs.primary,
          'completed' => t.success,
          'pending_approval' => t.pending,
          'terminated' => t.error,
          _ => cs.outline,
        };
    return [for (final e in m.entries) ChartItem(statusLabel(e.key), (e.value as num?) ?? 0, color(e.key))];
  }

  /// Placements by category — one calm primary colour (category colours stay on the category icon only).
  List<ChartItem> byCategory(BuildContext context) => [
        for (final c in ((s['by_category'] as List?) ?? []).cast<Map>())
          ChartItem('${c['name']}', (c['count'] as num?) ?? 0, Theme.of(context).colorScheme.primary),
      ];

  List<ChartItem> byCompany(BuildContext context, {int top = 8}) => [
        for (final c in ((s['by_company'] as List?) ?? []).cast<Map>().take(top))
          ChartItem('${c['company_name']}', (c['count'] as num?) ?? 0, Theme.of(context).colorScheme.primary),
      ];

  List<Map> get _monthly => ((s['monthly'] as List?) ?? []).cast<Map>();
  List<String> get monthLabels => [for (final m in _monthly) '${m['label']}'];

  Widget trend(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TrendLineChart(labels: monthLabels, series: [
      ('Applications', [for (final m in _monthly) (m['applications'] as num?) ?? 0], cs.onSurfaceVariant),
      ('Placements', [for (final m in _monthly) (m['placements'] as num?) ?? 0], cs.primary),
    ]);
  }
}
