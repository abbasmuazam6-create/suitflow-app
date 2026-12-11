import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/format.dart';
import 'pdf_brand.dart';

/// A printable account statement. [data] is the ledger JSON from the API:
/// `balance`, `opening_balance` and `entries` (date, type, debit, credit,
/// balance, note or reference).
Future<Uint8List> buildLedgerPdf({
  required String title,
  required String subtitle,
  required Map<String, dynamic> data,
  required String balanceLabel,
  PdfBrand? brand,
}) async {
  final document = pw.Document();
  final entries = [
    for (final entry in (data['entries'] as List? ?? const []))
      if (entry is Map) entry,
  ];

  String cell(Object? value) => value is num && value != 0 ? formatAmount(value) : '';

  document.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        buildBackground: (context) => watermark(brand),
      ),
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (brand != null) ...[
            brandHeader(brand, logoSize: 44, nameSize: 13),
            pw.Divider(thickness: 1),
          ],
          pw.Text(
            _ascii(title),
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(_ascii(subtitle), style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 10),
        ],
      ),
      footer: (context) => pw.Column(
        children: [
          if (noteFooter(brand) case final note?) note,
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              '${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ),
        ],
      ),
      build: (context) => [
        pw.TableHelper.fromTextArray(
          headers: const ['Date', 'Type', 'Details', 'Charged', 'Received', 'Balance'],
          border: pw.TableBorder.all(width: 0.6, color: PdfColors.grey700),
          headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignments: {
            3: pw.Alignment.centerRight,
            4: pw.Alignment.centerRight,
            5: pw.Alignment.centerRight,
          },
          data: [
            if (data['opening_balance'] is num && data['opening_balance'] != 0)
              ['', 'Opening', '', '', '', formatAmount(data['opening_balance'] as num)],
            for (final entry in entries)
              [
                '${entry['date'] ?? ''}',
                _ascii(humanize('${entry['type'] ?? ''}')),
                _ascii('${entry['note'] ?? entry['reference'] ?? ''}'),
                cell(entry['debit']),
                cell(entry['credit']),
                entry['balance'] is num ? formatAmount(entry['balance'] as num) : '',
              ],
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            '${_ascii(balanceLabel)}: ${formatAmount((data['balance'] as num?) ?? 0)}',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  return document.save();
}

String _ascii(String text) =>
    text.runes.map((r) => r < 128 ? String.fromCharCode(r) : '?').join();
