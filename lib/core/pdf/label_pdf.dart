import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/format.dart';

/// A sheet of price labels, three across, each with a scannable Code 128
/// barcode. [labels] are the rows from `GET /stock-items/labels`.
Future<Uint8List> buildLabelsPdf(List<Map<String, dynamic>> labels) async {
  final document = pw.Document();
  const width = 62 * PdfPageFormat.mm;
  const height = 36 * PdfPageFormat.mm;

  pw.Widget label(Map<String, dynamic> row) {
    final code = _ascii('${row['barcode']}');
    final detail = [
      if (row['size'] != null && '${row['size']}'.isNotEmpty) '${row['size']}',
      if (row['color'] != null && '${row['color']}'.isNotEmpty) '${row['color']}',
    ].join(' · ');
    final price = row['selling_price'];

    return pw.Container(
      width: width,
      height: height,
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey500, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            _ascii('${row['product'] ?? ''}'),
            maxLines: 1,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          pw.BarcodeWidget(
            barcode: pw.Barcode.code128(),
            data: code,
            width: width - 10,
            height: 34,
            drawText: false,
          ),
          pw.SizedBox(height: 1),
          pw.Text(code, style: const pw.TextStyle(fontSize: 8)),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(detail, style: const pw.TextStyle(fontSize: 7)),
              if (price is num)
                pw.Text(
                  formatAmount(price),
                  style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                ),
            ],
          ),
        ],
      ),
    );
  }

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(18),
      build: (context) => [
        pw.Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final row in labels) label(row)],
        ),
      ],
    ),
  );

  return document.save();
}

/// The built-in PDF fonts have no Urdu; keep to plain characters so a label
/// never fails to draw.
String _ascii(String text) =>
    text.runes.map((r) => r < 128 ? String.fromCharCode(r) : '?').join();
