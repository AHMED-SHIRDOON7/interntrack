import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../config.dart';
import 'ui.dart';
import '../theme/app_theme.dart';

/// Coordinator report (GET /reports/summary) as an A4 PDF: totals, placements by
/// status / category / company and the 6-month trend, with simple bar visuals.
class ReportPdf {
  ReportPdf._();

  static final _primary = PdfColor.fromInt(AppColors.primary.toARGB32());
  static final _secondary = PdfColor.fromInt(AppColors.accent.toARGB32());
  static final _grey = PdfColor.fromInt(AppColors.lightTextSecondary.toARGB32());
  static final _light = PdfColor.fromInt(AppColors.lightBorder.toARGB32());

  static String fileName() => 'InternTrack_Report_${apiDate(DateTime.now())}.pdf';

  static PdfColor _hex(String? hex) {
    final h = (hex ?? '').replaceAll('#', '');
    final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
    return v == null ? _primary : PdfColor.fromInt(v);
  }

  static Future<Uint8List> build(Map<String, dynamic> s) async {
    final totals = (s['totals'] as Map?)?.cast<String, dynamic>() ?? {};
    final byStatus = (s['by_status'] as Map?)?.cast<String, dynamic>() ?? {};
    final byCategory = ((s['by_category'] as List?) ?? []).cast<Map>();
    final byCompany = ((s['by_company'] as List?) ?? []).cast<Map>();
    final monthly = ((s['monthly'] as List?) ?? []).cast<Map>();
    final doc = pw.Document(title: 'Internship report', author: AppConfig.agencyName);

    pw.Widget heading(String t) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
          child: pw.Text(t, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _primary)),
        );

    pw.Widget barTable(List<(String, num, PdfColor)> rows, {String unit = ''}) {
      final max = rows.fold<num>(0, (a, r) => r.$2 > a ? r.$2 : a);
      return pw.Column(children: [
        for (final r in rows)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
            child: pw.Row(children: [
              pw.SizedBox(width: 150, child: pw.Text(r.$1, style: const pw.TextStyle(fontSize: 10), maxLines: 1)),
              pw.Expanded(
                child: pw.Container(
                  height: 10,
                  decoration: pw.BoxDecoration(color: _light, borderRadius: pw.BorderRadius.circular(3)),
                  child: max <= 0 || r.$2 <= 0
                      ? null
                      : pw.Row(children: [
                          pw.Expanded(
                            flex: r.$2.round(),
                            child: pw.Container(
                                decoration: pw.BoxDecoration(color: r.$3, borderRadius: pw.BorderRadius.circular(3))),
                          ),
                          if (max > r.$2) pw.Expanded(flex: (max - r.$2).round(), child: pw.SizedBox()),
                        ]),
                ),
              ),
              pw.SizedBox(
                width: 40,
                child: pw.Text('${r.$2}$unit',
                    textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
              ),
            ]),
          ),
      ]);
    }

    pw.Widget statBox(String label, Object? v) => pw.Container(
          width: 120,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _light), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('${v ?? 0}', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _primary)),
            pw.Text(label, style: pw.TextStyle(fontSize: 9, color: _grey)),
          ]),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _secondary, width: 2))),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Text('${AppConfig.appName} · ${AppConfig.agencyName}',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: _primary)),
            pw.Text('Generated ${fmtDateTime(DateTime.now().toIso8601String())}',
                style: pw.TextStyle(fontSize: 9, color: _grey)),
          ]),
        ),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: pw.TextStyle(fontSize: 9, color: _grey)),
        ),
        build: (ctx) => [
          pw.SizedBox(height: 10),
          pw.Text('Internship Placement Report', style: const pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
          pw.Text('Summary of students, companies, internships and placements',
              style: pw.TextStyle(fontSize: 11, color: _grey)),
          heading('Totals'),
          pw.Wrap(spacing: 8, runSpacing: 8, children: [
            statBox('Students', totals['students']),
            statBox('Companies', totals['companies']),
            statBox('Internships', totals['internships']),
            statBox('Applications', totals['applications']),
            statBox('Placements', totals['placements']),
            statBox('Certificates issued', totals['certificates']),
          ]),
          heading('Placements by status'),
          barTable([
            for (final e in byStatus.entries)
              (statusLabel(e.key), (e.value as num?) ?? 0, e.key == 'rejected' || e.key == 'terminated' ? _grey : _primary),
          ]),
          heading('Placements by category'),
          barTable([for (final c in byCategory) ('${c['name']}', (c['count'] as num?) ?? 0, _hex(c['color'] as String?))]),
          heading('Placements by company'),
          barTable([for (final c in byCompany) ('${c['company_name']}', (c['count'] as num?) ?? 0, _primary)]),
          heading('Last 6 months'),
          pw.TableHelper.fromTextArray(
            headers: ['Month', 'Applications', 'Placements'],
            data: [
              for (final m in monthly) ['${m['month']}', '${m['applications']}', '${m['placements']}']
            ],
            headerStyle: const pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
            headerDecoration: pw.BoxDecoration(color: _primary),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignments: {0: pw.Alignment.centerLeft, 1: pw.Alignment.center, 2: pw.Alignment.center},
            border: pw.TableBorder.all(color: _light),
          ),
          pw.SizedBox(height: 18),
          pw.Text('Rejected placements are not counted in the category and company figures.',
              style: pw.TextStyle(fontSize: 9, color: _grey)),
        ],
      ),
    );
    return doc.save();
  }

  /// Opens the system print / save-as-PDF dialog.
  static Future<void> export(Map<String, dynamic> summary) async {
    final bytes = await build(summary);
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName());
  }

  /// Share sheet (WhatsApp, e-mail, Drive …).
  static Future<void> share(Map<String, dynamic> summary) async {
    final bytes = await build(summary);
    await Printing.sharePdf(bytes: bytes, filename: fileName());
  }
}
