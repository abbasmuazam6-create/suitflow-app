import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/app.dart';
import 'package:suitflow_app/core/pdf/receipt_pdf.dart';

import 'support/fakes.dart';

void main() {
  final sale = {
    'id': 5,
    'customer': {'id': 1, 'name': 'Bashir'},
    'sold_on': '2026-12-05',
    'subtotal': 9000,
    'discount': 0,
    'total': 9000,
    'paid': 4000,
    'due': 5000,
    'items': [
      {'id': 1, 'product': 'Wash and wear', 'barcode': 'SF1', 'price': 4500},
      {'id': 2, 'product': 'Wash and wear', 'barcode': 'SF2', 'price': 4500},
    ],
  };

  Future<void> openSale(
    WidgetTester tester,
    FakePdfOutput pdf, {
    Map<String, bool> features = const {},
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeOverrides(
          FakeAuthRepository(
            user: userWith(const ['sales.view_all'], features: features),
          ),
          FakeTokenStorage('saved'),
          FakeResourceRepository(
            lists: {
              'sales': [sale],
            },
            records: {'sales/5': sale},
          ),
          pdf,
        ),
        child: const SuitFlowApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-5')));
    await tester.pumpAndSettle();
  }

  testWidgets('a sale can be printed as a receipt', (tester) async {
    final pdf = FakePdfOutput();
    await openSale(tester, pdf);

    await tester.tap(find.byKey(const Key('detail-receipt')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('receipt-roll')));
    await tester.pumpAndSettle();

    expect(pdf.shown, hasLength(1));
    expect(ascii.decode(pdf.shown.single.bytes.sublist(0, 4)), '%PDF');
  });

  testWidgets('a sale can also be printed as an A4 invoice', (tester) async {
    final pdf = FakePdfOutput();
    await openSale(tester, pdf);

    await tester.tap(find.byKey(const Key('detail-receipt')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('receipt-a4')));
    await tester.pumpAndSettle();

    expect(pdf.shown, hasLength(1));
    expect(ascii.decode(pdf.shown.single.bytes.sublist(0, 4)), '%PDF');
  });

  testWidgets('a sale detail shows figures, the customer and each suit', (
    tester,
  ) async {
    await openSale(tester, FakePdfOutput());

    expect(find.byKey(const Key('figure-total')), findsOneWidget);
    expect(find.byKey(const Key('figure-paid')), findsOneWidget);
    expect(find.byKey(const Key('figure-due')), findsOneWidget);
    expect(find.text('Wash and wear'), findsNWidgets(2));
    expect(find.text('Bashir'), findsWidgets);
  });

  testWidgets('the receipt button is hidden when the option is off', (
    tester,
  ) async {
    await openSale(
      tester,
      FakePdfOutput(),
      features: const {'sale_receipts': false},
    );

    expect(find.byKey(const Key('detail-receipt')), findsNothing);
  });

  test('a receipt totals what is due', () async {
    const data = ReceiptData(
      business: 'Alpha Suits',
      number: '5',
      date: '2026-12-05',
      lines: [ReceiptLine(name: 'Two piece', quantity: 2, unitPrice: 4500)],
      subtotal: 9000,
      discount: 0,
      total: 9000,
      paid: 4000,
    );

    expect(data.lines.single.total, 9000);
    expect(data.due, 5000);
    final bytes = await buildReceiptPdf(data);
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('both layouts build for a walk-in sale with a discount and many lines',
      () async {
    final data = ReceiptData(
      business: 'Alpha Suits',
      number: '8',
      date: '2026-12-08',
      paymentType: 'cash',
      lines: [
        for (var i = 0; i < 60; i++)
          ReceiptLine(name: 'Suit $i', quantity: 1, unitPrice: 4500),
      ],
      subtotal: 270000,
      discount: 5000,
      total: 265000,
      paid: 265000,
      note: 'Collected at the shop',
    );

    for (final layout in ReceiptLayout.values) {
      final bytes = await buildReceiptPdf(data, layout: layout);
      expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
    }
  });
}
