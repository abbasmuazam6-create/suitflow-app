import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/format.dart';
import 'pdf_brand.dart';

/// The two receipt layouts: a narrow till roll and a full A4 invoice.
enum ReceiptLayout { roll, a4 }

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
    this.paymentType,
    this.note,
    this.brand,
  });

  /// Logo, contact lines and footer note of the business, when known.
  final PdfBrand? brand;

  final String business;
  final String number;
  final String date;
  /// Empty means a walk-in customer.
  final String? customer;

  /// `cash` or `credit`.
  final String? paymentType;
  final List<ReceiptLine> lines;
  final int subtotal;
  final int discount;
  final int total;
  final int paid;
  final String? note;

  int get due => total - paid;
}

const _ink = PdfColor.fromInt(0xFF1E1B2E);
const _brand = PdfColor.fromInt(0xFF2A1A52);
const _accent = PdfColor.fromInt(0xFFB83A6B);
const _muted = PdfColor.fromInt(0xFF6B6880);
const _tint = PdfColor.fromInt(0xFFF1EEF8);
const _line = PdfColor.fromInt(0xFFC9C5D8);
const _white = PdfColor.fromInt(0xFFFFFFFF);

/// A receipt for a sale, as a till roll (80 mm) or a full A4 invoice. Both show
/// the business, number, date, customer (or walk-in), one line per product,
/// the totals, what was paid and what is still due.
Future<Uint8List> buildReceiptPdf(
  ReceiptData data, {
  ReceiptLayout layout = ReceiptLayout.roll,
}) async {
  final document = pw.Document(title: 'Receipt ${data.number}');
  if (layout == ReceiptLayout.a4) {
    _addInvoice(document, data);
  } else {
    _addRoll(document, data);
  }
  return document.save();
}

String _who(ReceiptData data) =>
    data.customer == null || data.customer!.isEmpty
        ? 'Walk-in customer'
        : _plain(data.customer!);

String _status(ReceiptData data) =>
    data.due > 0 ? 'BALANCE DUE' : 'PAID IN FULL';

String _method(ReceiptData data) => data.paymentType == 'credit'
    ? 'Credit'
    : (data.paymentType == 'cash' ? 'Cash' : '');

void _addRoll(pw.Document document, ReceiptData data) {
  const small = pw.TextStyle(fontSize: 8, color: _ink);
  const muted = pw.TextStyle(fontSize: 7.5, color: _muted);
  final bold = pw.TextStyle(
    fontSize: 8.5,
    fontWeight: pw.FontWeight.bold,
    color: _ink,
  );

  pw.Widget pair(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: muted),
            pw.Text(value, style: small),
          ],
        ),
      );

  pw.Widget amount(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: small),
            pw.Text(value, style: bold),
          ],
        ),
      );

  final rule = pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    child: pw.Divider(
      height: 1,
      thickness: 0.6,
      color: _line,
      borderStyle: pw.BorderStyle.dashed,
    ),
  );

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.roll80,
      margin: const pw.EdgeInsets.fromLTRB(12, 14, 12, 14),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          if (data.brand?.image != null)
            pw.Center(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Image(
                  data.brand!.image!,
                  width: 44,
                  height: 44,
                  fit: pw.BoxFit.contain,
                ),
              ),
            ),
          pw.Center(
            child: pw.Text(
              _plain(data.business),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: _brand,
              ),
            ),
          ),
          for (final line in [
            data.brand?.addressLine,
            data.brand?.contactLine,
            data.brand?.taxLine,
          ].whereType<String>())
            pw.Center(
              child: pw.Text(line, textAlign: pw.TextAlign.center, style: muted),
            ),
          pw.SizedBox(height: 2),
          pw.Center(child: pw.Text('SALE RECEIPT', style: muted)),
          rule,
          pair('Receipt no.', '#${data.number}'),
          pair('Date', data.date),
          pair('Customer', _who(data)),
          if (_method(data).isNotEmpty) pair('Payment', _method(data)),
          rule,
          pw.Row(
            children: [
              pw.Expanded(child: pw.Text('ITEM', style: muted)),
              pw.Text('AMOUNT', style: muted),
            ],
          ),
          pw.SizedBox(height: 3),
          for (final line in data.lines) ...[
            pw.Text(_plain(line.name), style: bold),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  '${line.quantity} x ${formatAmount(line.unitPrice)}',
                  style: muted,
                ),
                pw.Text(formatAmount(line.total), style: small),
              ],
            ),
            pw.SizedBox(height: 4),
          ],
          rule,
          amount('Subtotal', formatAmount(data.subtotal)),
          if (data.discount > 0)
            amount('Discount', '- ${formatAmount(data.discount)}'),
          pw.SizedBox(height: 3),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            decoration: const pw.BoxDecoration(
              color: _brand,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(3)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'TOTAL',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _white,
                  ),
                ),
                pw.Text(
                  formatAmount(data.total),
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: _white,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 3),
          amount('Paid', formatAmount(data.paid)),
          if (data.due > 0) amount('Balance due', formatAmount(data.due)),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 3,
              ),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(
                  color: data.due > 0 ? _accent : _brand,
                  width: 0.8,
                ),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
              ),
              child: pw.Text(
                _status(data),
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: data.due > 0 ? _accent : _brand,
                ),
              ),
            ),
          ),
          if (data.note != null && data.note!.isNotEmpty) ...[
            rule,
            pw.Text(_plain(data.note!), style: muted),
          ],
          rule,
          pw.Center(
            child: pw.Text(
              'Thank you for your business',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: _brand,
              ),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Center(
            child: pw.Text('Goods once sold are returned as agreed.', style: muted),
          ),
          if (noteFooter(data.brand, style: muted) case final note?) ...[
            pw.SizedBox(height: 3),
            pw.Center(child: note),
          ],
        ],
      ),
    ),
  );
}

void _addInvoice(pw.Document document, ReceiptData data) {
  const body = pw.TextStyle(fontSize: 10, color: _ink);
  const muted = pw.TextStyle(fontSize: 9, color: _muted);
  final head = pw.TextStyle(
    fontSize: 9,
    fontWeight: pw.FontWeight.bold,
    color: _white,
  );
  final strong = pw.TextStyle(
    fontSize: 10,
    fontWeight: pw.FontWeight.bold,
    color: _ink,
  );

  pw.Widget cell(
    String text, {
    pw.TextStyle? style,
    pw.Alignment align = pw.Alignment.centerLeft,
    PdfColor? fill,
  }) =>
      pw.Container(
        alignment: align,
        color: fill,
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: pw.Text(text, style: style ?? body),
      );

  pw.Widget total(String label, String value, {bool big = false}) =>
      pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: 10, vertical: big ? 8 : 5),
        color: big ? _brand : null,
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: big
                  ? pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: _white,
                    )
                  : body,
            ),
            pw.Text(
              value,
              style: big
                  ? pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: _white,
                    )
                  : strong,
            ),
          ],
        ),
      );

  document.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 46),
        buildBackground: (context) => watermark(data.brand),
      ),
      footer: (context) => pw.Column(
        children: [
          if (noteFooter(data.brand, style: muted) case final note?) ...[
            note,
            pw.SizedBox(height: 4),
          ],
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('${_plain(data.business)}  |  Receipt #${data.number}', style: muted),
              pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', style: muted),
            ],
          ),
        ],
      ),
      build: (context) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(18),
          decoration: const pw.BoxDecoration(
            color: _brand,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (data.brand?.image != null) ...[
                pw.Container(
                  width: 54,
                  height: 54,
                  padding: const pw.EdgeInsets.all(4),
                  decoration: const pw.BoxDecoration(
                    color: _white,
                    borderRadius: pw.BorderRadius.all(pw.Radius.circular(5)),
                  ),
                  child: pw.Image(data.brand!.image!, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(width: 12),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _plain(data.business),
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: _white,
                      ),
                    ),
                    for (final line in [
                      data.brand?.addressLine,
                      data.brand?.contactLine,
                      data.brand?.taxLine,
                    ].whereType<String>())
                      pw.Text(
                        line,
                        style: const pw.TextStyle(fontSize: 8.5, color: _white),
                      ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'RECEIPT',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: _white,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    '#${data.number}',
                    style: const pw.TextStyle(fontSize: 11, color: _white),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _tint,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('BILLED TO', style: muted),
                    pw.SizedBox(height: 4),
                    pw.Text(_who(data), style: strong),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _tint,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('DATE', style: muted),
                    pw.SizedBox(height: 4),
                    pw.Text(data.date, style: strong),
                    if (_method(data).isNotEmpty) ...[
                      pw.SizedBox(height: 8),
                      pw.Text('PAYMENT', style: muted),
                      pw.SizedBox(height: 4),
                      pw.Text(_method(data), style: strong),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 18),
        pw.Table(
          border: pw.TableBorder.all(color: _line, width: 0.6),
          columnWidths: const {
            0: pw.FixedColumnWidth(30),
            1: pw.FlexColumnWidth(4),
            2: pw.FixedColumnWidth(44),
            3: pw.FixedColumnWidth(84),
            4: pw.FixedColumnWidth(92),
          },
          children: [
            pw.TableRow(
              repeat: true,
              children: [
                cell('#', style: head, fill: _brand),
                cell('Item', style: head, fill: _brand),
                cell('Qty', style: head, fill: _brand, align: pw.Alignment.centerRight),
                cell('Unit price', style: head, fill: _brand, align: pw.Alignment.centerRight),
                cell('Amount', style: head, fill: _brand, align: pw.Alignment.centerRight),
              ],
            ),
            for (var i = 0; i < data.lines.length; i++)
              pw.TableRow(
                children: [
                  cell('${i + 1}', style: muted, fill: i.isOdd ? _tint : null),
                  cell(_plain(data.lines[i].name), fill: i.isOdd ? _tint : null),
                  cell(
                    '${data.lines[i].quantity}',
                    align: pw.Alignment.centerRight,
                    fill: i.isOdd ? _tint : null,
                  ),
                  cell(
                    formatAmount(data.lines[i].unitPrice),
                    align: pw.Alignment.centerRight,
                    fill: i.isOdd ? _tint : null,
                  ),
                  cell(
                    formatAmount(data.lines[i].total),
                    style: strong,
                    align: pw.Alignment.centerRight,
                    fill: i.isOdd ? _tint : null,
                  ),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: data.due > 0 ? _accent : _brand,
                        width: 1,
                      ),
                      borderRadius: const pw.BorderRadius.all(
                        pw.Radius.circular(4),
                      ),
                    ),
                    child: pw.Text(
                      _status(data),
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: data.due > 0 ? _accent : _brand,
                      ),
                    ),
                  ),
                  if (data.note != null && data.note!.isNotEmpty) ...[
                    pw.SizedBox(height: 12),
                    pw.Text('NOTE', style: muted),
                    pw.SizedBox(height: 3),
                    pw.Text(_plain(data.note!), style: body),
                  ],
                ],
              ),
            ),
            pw.SizedBox(width: 24),
            pw.SizedBox(
              width: 220,
              child: pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _line, width: 0.6),
                ),
                child: pw.Column(
                  children: [
                    total('Subtotal', formatAmount(data.subtotal)),
                    if (data.discount > 0)
                      total('Discount', '- ${formatAmount(data.discount)}'),
                    total('Total', formatAmount(data.total), big: true),
                    total('Paid', formatAmount(data.paid)),
                    if (data.due > 0)
                      total('Balance due', formatAmount(data.due)),
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 56),
        pw.Row(
          children: [
            pw.Expanded(child: _signature('Customer signature', muted)),
            pw.SizedBox(width: 40),
            pw.Expanded(child: _signature('Authorised signature', muted)),
          ],
        ),
        pw.SizedBox(height: 22),
        pw.Center(
          child: pw.Text(
            'Thank you for your business.',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _brand,
            ),
          ),
        ),
      ],
    ),
  );
}

pw.Widget _signature(String label, pw.TextStyle style) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Divider(height: 1, thickness: 0.6, color: _muted),
        pw.SizedBox(height: 4),
        pw.Text(label, style: style),
      ],
    );

String _plain(String text) =>
    text.runes.map((r) => r < 128 ? String.fromCharCode(r) : '?').join();
