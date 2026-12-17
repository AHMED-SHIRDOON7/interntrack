import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../config.dart';
import '../models/models.dart';
import 'ui.dart';
import '../theme/app_theme.dart';

/// Builds and shares the internship completion certificate (A4 landscape PDF).
class CertificatePdf {
  CertificatePdf._();

  static final _primary = PdfColor.fromInt(AppColors.primary.toARGB32());
  static final _primaryDark = PdfColor.fromInt(AppColors.headerDark.toARGB32());
  static final _secondary = PdfColor.fromInt(AppColors.accent.toARGB32());
  static final _grey = PdfColor.fromInt(AppColors.lightTextSecondary.toARGB32());

  static String fileName(Placement p) => 'Certificate_${p.certificateNo ?? p.id}.pdf';

  static Future<Uint8List> build(Placement p) async {
    final doc = pw.Document(title: 'Internship Certificate ${p.certificateNo}', author: AppConfig.agencyName);
    final student = p.student?.fullName ?? p.studentName;
    final institution = p.student?.institution ?? p.institution ?? '';
    final ev = p.evaluation;
    final weeks = p.internship?.durationWeeks ?? p.durationWeeks;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => pw.Container(
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _primary, width: 4)),
          padding: const pw.EdgeInsets.all(6),
          child: pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border.all(color: _secondary, width: 1.5)),
            padding: const pw.EdgeInsets.symmetric(horizontal: 48, vertical: 28),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(AppConfig.agencyName.toUpperCase(),
                        style: pw.TextStyle(color: _primaryDark, fontWeight: pw.FontWeight.bold, fontSize: 12, letterSpacing: 2)),
                    pw.Text('No. ${p.certificateNo ?? '-'}', style: pw.TextStyle(color: _grey, fontSize: 11)),
                  ],
                ),
                pw.SizedBox(height: 26),
                pw.Text('CERTIFICATE', style: pw.TextStyle(color: _primary, fontSize: 40, fontWeight: pw.FontWeight.bold, letterSpacing: 6)),
                pw.Text('OF INTERNSHIP COMPLETION', style: pw.TextStyle(color: _secondary, fontSize: 15, letterSpacing: 4, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Text('Internship Placement & Tracking Programme', style: pw.TextStyle(color: _grey, fontSize: 11)),
                pw.SizedBox(height: 22),
                pw.Text('This is to certify that', style: pw.TextStyle(fontSize: 13, color: _grey)),
                pw.SizedBox(height: 8),
                pw.Text(student, style: const pw.TextStyle(fontSize: 30, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                pw.Container(width: 320, height: 1.2, color: _secondary, margin: const pw.EdgeInsets.symmetric(vertical: 6)),
                if (institution.isNotEmpty) pw.Text('of $institution', style: pw.TextStyle(fontSize: 12, color: _grey)),
                pw.SizedBox(height: 12),
                pw.Text('has successfully completed an internship as', style: const pw.TextStyle(fontSize: 13)),
                pw.SizedBox(height: 4),
                pw.Text(p.internshipTitle, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _primaryDark)),
                pw.SizedBox(height: 4),
                pw.Text('at ${p.companyName}', style: const pw.TextStyle(fontSize: 13)),
                pw.SizedBox(height: 4),
                pw.Text('from ${fmtDate(p.startDate)} to ${fmtDate(p.endDate)} ($weeks weeks)', style: pw.TextStyle(fontSize: 12, color: _grey)),
                if (ev != null) ...[
                  pw.SizedBox(height: 10),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: pw.BoxDecoration(color: PdfColor.fromInt(AppTheme.lightScheme.secondaryContainer.toARGB32()), borderRadius: pw.BorderRadius.circular(12)),
                    child: pw.Text(
                      'Overall performance: ${ev.overallScore.toStringAsFixed(0)}%  -  ${_rec(ev.recommendation)}',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(AppTheme.lightScheme.onSecondaryContainer.toARGB32())),
                    ),
                  ),
                ],
                pw.Spacer(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    _signature(p.workplaceSupervisor ?? p.companyName, 'Workplace Supervisor, ${p.companyName}'),
                    pw.Column(children: [
                      pw.Container(
                        width: 64,
                        height: 64,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(color: _primary, width: 2)),
                        child: pw.Text('ITP', style: pw.TextStyle(color: _primary, fontWeight: pw.FontWeight.bold, fontSize: 16)),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text('Issued ${fmtDate(p.certificateDate)}', style: pw.TextStyle(fontSize: 10, color: _grey)),
                    ]),
                    _signature(AppConfig.agencyName, 'Placement Coordinator'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _signature(String name, String role) => pw.Column(
        children: [
          pw.Container(width: 190, height: 1, color: PdfColors.black),
          pw.SizedBox(height: 4),
          pw.Text(name, style: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          pw.Text(role, style: pw.TextStyle(fontSize: 9.5, color: _grey)),
        ],
      );

  static String _rec(String r) => switch (r) {
        'highly_recommended' => 'Highly recommended',
        'recommended' => 'Recommended',
        _ => 'Not recommended',
      };

  /// Opens the system dialog (Save as PDF / print).
  static Future<void> download(Placement p) async {
    final bytes = await build(p);
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName(p));
  }

  /// Opens the share sheet with the PDF file.
  static Future<void> share(Placement p) async {
    final bytes = await build(p);
    await Printing.sharePdf(bytes: bytes, filename: fileName(p));
  }
}
