import 'package:flutter/material.dart';

import '../../services/repository.dart';
import '../../utils/report_pdf.dart';
import '../../utils/ui.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import 'summary_charts.dart';
import '../../services/data_sync.dart';

/// Coordinator "Reports": totals, charts (status, category, company, monthly) and PDF export / share.
class ReportsTab extends StatefulWidget {
  const ReportsTab({super.key});

  @override
  State<ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<ReportsTab> with AutoRefresh {
  late Future<Map<String, dynamic>> _future = Repo.reportsSummary();
  bool _exporting = false;

  @override
  Future<void> reloadData() async {
    final f = Repo.reportsSummary();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _pdf(Map<String, dynamic> s, {required bool share}) async {
    setState(() => _exporting = true);
    await runAction(context, () async {
      share ? await ReportPdf.share(s) : await ReportPdf.export(s);
      return share ? 'Report ready to share' : 'Report PDF created';
    });
    if (mounted) setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: refresh,
      child: FutureView<Map<String, dynamic>>(
        future: _future,
        onRetry: refresh,
        loading: const DashboardSkeleton(),
        builder: (s) {
          final charts = SummaryCharts(s);
          final t = charts.totals;
          int n(String k) => (t[k] as num?)?.toInt() ?? 0;
          final children = <Widget>[
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _exporting ? null : () => _pdf(s, share: false),
                  icon: _exporting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('Export PDF'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _pdf(s, share: true),
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Share'),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            StatGrid([
              StatCard(label: 'Students', value: n('students'), icon: Icons.school_rounded),
              StatCard(label: 'Companies', value: n('companies'), icon: Icons.business_rounded),
              StatCard(label: 'Internships', value: n('internships'), icon: Icons.work_rounded),
              StatCard(label: 'Applications', value: n('applications'), icon: Icons.description_rounded),
              StatCard(label: 'Placements', value: n('placements'), icon: Icons.badge_rounded),
              StatCard(label: 'Certificates', value: n('certificates'), icon: Icons.workspace_premium_rounded),
            ]),
            ChartCard(
              title: 'Placements by status',
              icon: Icons.donut_large_rounded,
              child: DonutChart(items: charts.byStatus(context), centerLabel: 'placements'),
            ),
            ChartCard(
              title: 'Placements by category',
              subtitle: 'Rejected placements are not counted',
              icon: Icons.category_rounded,
              child: SimpleBarChart(items: charts.byCategory(context)),
            ),
            ChartCard(
              title: 'Top companies',
              subtitle: 'Placements per company (excluding rejected)',
              icon: Icons.business_center_rounded,
              child: SimpleBarChart(items: charts.byCompany(context)),
            ),
            ChartCard(
              title: 'Monthly trend',
              subtitle: 'Applications and placements, last 6 months',
              icon: Icons.show_chart_rounded,
              child: charts.trend(context),
            ),
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [for (var i = 0; i < children.length; i++) children[i].staggered(i)],
          );
        },
      ),
    );
  }
}
