import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/format.dart';

class ReceiptLine {
  const ReceiptLine({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final String name;
  final int quantity;
  final int unitPrice;

  int get total => quantity * unitPrice;
}

class ReceiptData {
  const ReceiptData({
    required this.business,
    required this.number,
    required this.date,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.paid,
    this.customer,
    this.note,
  });

  final String business;
  final String number;
  final String date;
  final String? customer;
  final List<ReceiptLine> lines;
  final int subtotal;
  final int discount;
  final int total;
  final int paid;
  final String? note;

  int get due => total - paid;
}

/// A receipt for a sale on an 80 mm roll: business, number and date, one line
/// per product with quantity and amount, then the totals and what is still due.
Future<Uint8List> buildReceiptPdf(ReceiptData data) async {
  final document = pw.Document();
  const small = pw.TextStyle(fontSize: 8);
  final bold = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);

  pw.Widget row(String label, String value, {bool strong = false}) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: strong ? bold : small),
          pw.Text(value, style: strong ? bold : small),
        ],
      );

  final rule = pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed);

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.roll80,
      margin: const pw.EdgeInsets.all(10),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Center(
            child: pw.Text(
              _plain(data.business),
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Center(child: pw.Text('Sale receipt', style: small)),
          rule,
          row('Receipt no.', data.number),
          row('Date', data.date),
          if (data.customer != null && data.customer!.isNotEmpty)
            row('Customer', _plain(data.customer!)),
          rule,
          for (final line in data.lines) ...[
            pw.Text(_plain(line.name), style: bold),
            row(
              '${line.quantity} x ${formatAmount(line.unitPrice)}',
              formatAmount(line.total),
            ),
            pw.SizedBox(height: 3),
          ],
          rule,
          row('Subtotal', formatAmount(data.subtotal)),
          if (data.discount > 0) row('Discount', formatAmount(data.discount)),
          row('Total', formatAmount(data.total), strong: true),
          row('Paid', formatAmount(data.paid)),
          if (data.due > 0) row('Due', formatAmount(data.due), strong: true),
          if (data.note != null && data.note!.isNotEmpty) ...[
            rule,
            pw.Text(_plain(data.note!), style: small),
          ],
          rule,
          pw.Center(child: pw.Text('Thank you', style: small)),
        ],
      ),
    ),
  );

  return document.save();
}

String _plain(String text) =>
    text.runes.map((r) => r < 128 ? String.fromCharCode(r) : '?').join();
