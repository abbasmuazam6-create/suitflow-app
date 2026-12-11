import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/pdf/ledger_pdf.dart';
import 'package:suitflow_app/core/pdf/pdf_brand.dart';
import 'package:suitflow_app/core/pdf/receipt_pdf.dart';
import 'package:suitflow_app/core/pdf/report_pdf.dart';

import 'business_profile_test.dart' show adminWith, pumpScreen;
import 'support/fakes.dart';

/// A 1 x 1 PNG.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

PdfBrand _brand({Uint8List? logo}) => PdfBrand(
      name: 'Alpha Suits',
      phone: '0300 1234567',
      email: 'info@alpha.pk',
      address: 'Main Bazaar, Multan',
      taxNumber: 'NTN 123',
      footerNote: 'Thank you for shopping with us',
      logo: logo,
    );

bool _isPdf(Uint8List bytes) => ascii.decode(bytes.sublist(0, 4)) == '%PDF';

void main() {
  test('a letterhead is a PDF with or without a logo', () async {
    expect(_isPdf(await buildLetterheadPdf(_brand(logo: _png))), isTrue);
    expect(_isPdf(await buildLetterheadPdf(_brand())), isTrue);
  });

  test('a logo that is not a picture is left out instead of failing', () {
    final brand = _brand(logo: Uint8List.fromList([1, 2, 3]));
    expect(brand.hasLogo, isFalse);
    expect(_brand(logo: _png).hasLogo, isTrue);
  });

  test('contact lines and non-Latin text are printable', () {
    final brand = PdfBrand(name: 'الف', phone: '0300', email: 'a@b.pk');
    expect(brand.contactLine, '0300  |  a@b.pk');
    expect(plainText(brand.name), '???');
  });

  test('reports, ledgers and A4 receipts carry the brand', () async {
    final brand = _brand(logo: _png);
    final report = await buildReportPdf(
      business: 'Alpha Suits',
      title: 'Sales',
      period: 'December',
      generatedOn: '2026-12-11',
      brand: brand,
      sections: const [
        PdfSection(rows: [
          ['Total', '1,000'],
        ]),
      ],
    );
    final ledger = await buildLedgerPdf(
      title: 'Ledger',
      subtitle: '2026-12-11',
      balanceLabel: 'Owes you',
      brand: brand,
      data: {'balance': 0, 'entries': <Object?>[]},
    );
    final invoice = await buildReceiptPdf(
      ReceiptData(
        business: 'Alpha Suits',
        number: '7',
        date: '2026-12-11',
        lines: const [ReceiptLine(name: 'Two piece', quantity: 1, unitPrice: 9000)],
        subtotal: 9000,
        discount: 0,
        total: 9000,
        paid: 9000,
        brand: brand,
      ),
      layout: ReceiptLayout.a4,
    );
    final roll = await buildReceiptPdf(
      ReceiptData(
        business: 'Alpha Suits',
        number: '8',
        date: '2026-12-11',
        lines: const [ReceiptLine(name: 'Two piece', quantity: 1, unitPrice: 9000)],
        subtotal: 9000,
        discount: 0,
        total: 9000,
        paid: 9000,
        brand: brand,
      ),
    );
    for (final bytes in [report, ledger, invoice, roll]) {
      expect(_isPdf(bytes), isTrue);
    }
  });

  testWidgets('the profile page prints a letterhead', (tester) async {
    final pdf = FakePdfOutput();
    await pumpScreen(tester, user: adminWith(), pdf: pdf);
    await tester.scrollUntilVisible(
      find.byKey(const Key('print-letterhead')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('print-letterhead')));
    await tester.pumpAndSettle();

    expect(pdf.shown, hasLength(1));
    expect(pdf.shown.single.name, 'letterhead.pdf');
    expect(_isPdf(pdf.shown.single.bytes), isTrue);
  });
}
