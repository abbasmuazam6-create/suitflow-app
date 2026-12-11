import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_brand.dart';

/// One block of a printed report: a table (headers and rows) or a two-column
/// list of figures (rows of label and value).
class PdfSection {
  const PdfSection({
    this.title,
    this.headers = const [],
    required this.rows,
    this.rightAligned = const {},
  });

  final String? title;

  /// Empty for a figures block, which prints as label and value.
  final List<String> headers;
  final List<List<String>> rows;

  /// Column positions that hold numbers.
  final Set<int> rightAligned;

  bool get isFigures => headers.isEmpty;
}

/// A professional report: business and title on top, every table fully
/// bordered with a shaded header row, page numbers at the foot. All text is
/// plain Latin because the built-in PDF fonts have no Urdu.
Future<Uint8List> buildReportPdf({
  required String business,
  required String title,
  required String period,
  required String generatedOn,
  required List<PdfSection> sections,
  PdfBrand? brand,
}) async {
  final document = pw.Document();
  final wide = sections.any((s) => s.headers.length > 6);
  final border = pw.TableBorder.all(width: 0.6, color: PdfColors.grey700);

  pw.Widget table(PdfSection section) {
    if (section.isFigures) {
      return pw.TableHelper.fromTextArray(
        headers: null,
        data: section.rows,
        border: border,
        cellStyle: const pw.TextStyle(fontSize: 9),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        cellAlignments: {1: pw.Alignment.centerRight},
        columnWidths: {
          0: const pw.FlexColumnWidth(2),
          1: const pw.FlexColumnWidth(1),
        },
      );
    }
    return pw.TableHelper.fromTextArray(
      headers: section.headers,
      data: section.rows,
      border: border,
      headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 9),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      cellAlignments: {
        for (final i in section.rightAligned) i: pw.Alignment.centerRight,
      },
      headerAlignments: {
        for (final i in section.rightAligned) i: pw.Alignment.centerRight,
      },
    );
  }

  document.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: wide ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        buildBackground: (context) => watermark(brand),
      ),
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (brand != null)
            brandHeader(brand, logoSize: 44, nameSize: 13)
          else
            pw.Text(
              _plain(business),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          pw.SizedBox(height: 6),
          pw.Text(
            _plain(title),
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            _plain('$period   Printed $generatedOn'),
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.Divider(thickness: 1),
        ],
      ),
      footer: (context) => pw.Column(
        children: [
          if (noteFooter(brand) case final note?) note,
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ),
        ],
      ),
      build: (context) => [
        for (final section in sections) ...[
          if (section.title != null && section.title!.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
              child: pw.Text(
                _plain(section.title!),
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          table(section),
        ],
      ],
    ),
  );

  return document.save();
}

String _plain(String text) =>
    text.runes.map((r) => r < 128 ? String.fromCharCode(r) : '?').join();
