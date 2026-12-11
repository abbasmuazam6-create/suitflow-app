import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// The business's identity as printed on PDFs: name, contact details, an
/// optional logo and a footer note. PDFs are Latin only, so anything else
/// prints as `?`.
class PdfBrand {
  PdfBrand({
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.taxNumber,
    this.footerNote,
    Uint8List? logo,
  }) : image = _decode(logo);

  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final String? taxNumber;
  final String? footerNote;

  /// Null when there is no logo or it cannot be read.
  final pw.MemoryImage? image;

  static pw.MemoryImage? _decode(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    try {
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  bool get hasLogo => image != null;

  /// Phone and email on one line.
  String? get contactLine {
    final parts = [phone, email].whereType<String>().toList();
    return parts.isEmpty ? null : parts.map(plainText).join('  |  ');
  }

  String? get addressLine => address == null ? null : plainText(address!);

  String? get taxLine =>
      taxNumber == null ? null : 'Tax no. ${plainText(taxNumber!)}';
}

String plainText(String text) =>
    text.runes.map((r) => r < 128 ? String.fromCharCode(r) : '?').join();

/// Logo (when there is one) beside the name and contact lines.
pw.Widget brandHeader(
  PdfBrand brand, {
  double logoSize = 52,
  PdfColor ink = PdfColors.black,
  PdfColor muted = PdfColors.grey700,
  double nameSize = 16,
}) {
  final lines = [brand.addressLine, brand.contactLine, brand.taxLine]
      .whereType<String>()
      .toList();
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      if (brand.image != null) ...[
        pw.SizedBox(
          width: logoSize,
          height: logoSize,
          child: pw.Image(brand.image!, fit: pw.BoxFit.contain),
        ),
        pw.SizedBox(width: 12),
      ],
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              plainText(brand.name),
              style: pw.TextStyle(
                fontSize: nameSize,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
            for (final line in lines)
              pw.Text(line, style: pw.TextStyle(fontSize: 8.5, color: muted)),
          ],
        ),
      ),
    ],
  );
}

/// The logo, large and faint, centred behind a page's content. Nothing when
/// the business has no logo.
pw.Widget watermark(PdfBrand? brand, {double size = 320, double opacity = 0.07}) {
  final image = brand?.image;
  if (image == null) return pw.SizedBox();
  return pw.FullPage(
    ignoreMargins: true,
    child: pw.Center(
      child: pw.Opacity(
        opacity: opacity,
        child: pw.Image(image, width: size, height: size, fit: pw.BoxFit.contain),
      ),
    ),
  );
}

/// The page footer line: the business's own note, when it has one.
pw.Widget? noteFooter(PdfBrand? brand, {pw.TextStyle? style}) {
  final note = brand?.footerNote;
  if (note == null || note.trim().isEmpty) return null;
  return pw.Text(
    plainText(note),
    textAlign: pw.TextAlign.center,
    style: style ?? const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
  );
}

/// An empty A4 page with the business's header, a faint logo watermark and
/// the footer note, ready to print on and write or type over.
Future<Uint8List> buildLetterheadPdf(PdfBrand brand) async {
  final document = pw.Document(title: 'Letterhead');
  document.addPage(
    pw.Page(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
        buildBackground: (context) => watermark(brand, size: 360),
      ),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          brandHeader(brand, logoSize: 64, nameSize: 22),
          pw.SizedBox(height: 8),
          pw.Divider(thickness: 1.2, color: PdfColors.grey700),
          pw.Spacer(),
          pw.Divider(thickness: 0.6, color: PdfColors.grey500),
          noteFooter(brand) ??
              pw.Text(
                plainText(brand.name),
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
              ),
        ],
      ),
    ),
  );
  return document.save();
}
