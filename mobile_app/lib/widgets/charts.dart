import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// One value of a chart: label, value and colour (brand or category colour).
class ChartItem {
  final String label;
  final num value;
  final Color color;
  const ChartItem(this.label, this.value, this.color);
}

/// Card with a title (and optional subtitle) around a chart.
class ChartCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Widget child;
  const ChartCard({super.key, required this.title, required this.icon, required this.child, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 19, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            ]),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 27),
                child: Text(subtitle!, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

double _niceMax(num max) {
  if (max <= 4) return 4;
  final step = math.pow(10, (math.log(max) / math.ln10).floor()).toDouble();
  final m = (max / step).ceil() * step;
  return m < max * 1.1 ? m + step / 2 : m.toDouble();
}

/// Vertical bar chart with short labels under the bars and the full label in the tooltip.
class SimpleBarChart extends StatelessWidget {
  final List<ChartItem> items;
  final double height;
  final String unit;
  const SimpleBarChart({super.key, required this.items, this.height = 210, this.unit = ''});

  String _short(String s) => s.length <= 9 ? s : '${s.substring(0, 8)}…';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (items.isEmpty) return _NoData(height: height);
    final maxV = items.map((e) => e.value).reduce(math.max);
    final top = _niceMax(maxV);
    final width = items.length > 6 ? items.length * 56.0 : null;
    final chart = SizedBox(
      height: height,
      width: width,
      child: BarChart(
        BarChartData(
          maxY: top,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: top / 4,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: cs.outlineVariant.withValues(alpha: 0.6), strokeWidth: 1, dashArray: [4, 4]),
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => cs.inverseSurface,
              tooltipBorderRadius: BorderRadius.circular(10),
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                '${items[g.x].label}\n',
                TextStyle(color: cs.onInverseSurface, fontWeight: FontWeight.w600, fontSize: 12),
                children: [
                  TextSpan(
                      text: '${rod.toY.toStringAsFixed(rod.toY % 1 == 0 ? 0 : 1)}$unit',
                      style: TextStyle(color: cs.onInverseSurface, fontWeight: FontWeight.w400)),
                ],
              ),
            ),
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: top / 4,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(v.toStringAsFixed(0), style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= items.length) return const SizedBox.shrink();
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(_short(items[i].label), style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < items.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: items[i].value.toDouble(),
                  width: 20,
                  color: items[i].color,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  backDrawRodData:
                      BackgroundBarChartRodData(show: true, toY: top, color: cs.surfaceContainerHighest.withValues(alpha: 0.5)),
                ),
              ]),
          ],
        ),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
      ),
    );
    if (width == null) return chart;
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: chart);
  }
}

/// Donut chart with total in the middle and a legend.
class DonutChart extends StatefulWidget {
  final List<ChartItem> items;
  final String centerLabel;
  const DonutChart({super.key, required this.items, this.centerLabel = 'total'});

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = widget.items.where((e) => e.value > 0).toList();
    if (items.isEmpty) return const _NoData(height: 160);
    final total = items.fold<num>(0, (a, b) => a + b.value);
    return Column(children: [
      SizedBox(
        height: 180,
        child: Stack(alignment: Alignment.center, children: [
          PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 52,
              pieTouchData: PieTouchData(touchCallback: (e, r) {
                if (!e.isInterestedForInteractions || r?.touchedSection == null) {
                  if (_touched != -1) setState(() => _touched = -1);
                  return;
                }
                setState(() => _touched = r!.touchedSection!.touchedSectionIndex);
              }),
              sections: [
                for (var i = 0; i < items.length; i++)
                  PieChartSectionData(
                    value: items[i].value.toDouble(),
                    color: items[i].color,
                    radius: i == _touched ? 38 : 30,
                    title: i == _touched ? '${(items[i].value / total * 100).round()}%' : '',
                    titleStyle: TextStyle(color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
              ],
            ),
            duration: const Duration(milliseconds: 400),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$total', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            Text(widget.centerLabel, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 14, runSpacing: 6, alignment: WrapAlignment.center, children: [
        for (final e in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: e.color, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Flexible(
              child: Text('${e.label} (${e.value})',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ),
          ]),
      ]),
    ]);
  }
}

/// Line chart for a monthly trend (one or two series).
class TrendLineChart extends StatelessWidget {
  final List<String> labels;
  final List<(String name, List<num> values, Color color)> series;
  final double height;
  const TrendLineChart({super.key, required this.labels, required this.series, this.height = 200});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (labels.isEmpty || series.isEmpty) return _NoData(height: height);
    final maxV = series.expand((s) => s.$2).fold<num>(0, math.max);
    final top = _niceMax(maxV);
    return Column(children: [
      SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: top,
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: top / 4,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: cs.outlineVariant.withValues(alpha: 0.6), strokeWidth: 1, dashArray: [4, 4]),
            ),
            borderData: FlBorderData(show: false),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => cs.inverseSurface,
                fitInsideHorizontally: true,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem('${series[s.barIndex].$1}: ${s.y.toInt()}',
                        TextStyle(color: cs.onInverseSurface, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: top / 4,
                  getTitlesWidget: (v, meta) => SideTitleWidget(
                    meta: meta,
                    child: Text(v.toStringAsFixed(0), style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 26,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= labels.length || v != i.toDouble()) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(labels[i], style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              for (final s in series)
                LineChartBarData(
                  spots: [for (var i = 0; i < s.$2.length; i++) FlSpot(i.toDouble(), s.$2[i].toDouble())],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: s.$3,
                  barWidth: 3,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(show: true, color: s.$3.withValues(alpha: 0.12)),
                ),
            ],
          ),
          duration: const Duration(milliseconds: 600),
        ),
      ),
      if (series.length > 1) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 14, children: [
          for (final s in series)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 14, height: 4, decoration: BoxDecoration(color: s.$3, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 5),
              Flexible(
                child: Text(s.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ),
            ]),
        ]),
      ],
    ]);
  }
}

class _NoData extends StatelessWidget {
  final double height;
  const _NoData({required this.height});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: height * 0.6,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bar_chart_rounded, size: 40, color: cs.outline),
          const SizedBox(height: 6),
          Text('No data yet', style: TextStyle(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
