import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/pdf/label_pdf.dart';
import 'package:suitflow_app/core/pdf/ledger_pdf.dart';

void main() {
  test('a label sheet is a PDF', () async {
    final bytes = await buildLabelsPdf([
      {
        'barcode': 'SF-0001',
        'product': 'Wash and wear',
        'selling_price': 4500,
        'size': 'L',
        'color': 'Navy',
      },
      {'barcode': 'SF-0002', 'product': 'Cotton', 'selling_price': 3000},
    ]);

    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('a ledger statement is a PDF', () async {
    final bytes = await buildLedgerPdf(
      title: 'Ledger - Bashir',
      subtitle: '2026-12-05',
      balanceLabel: 'Owes you',
      data: {
        'balance': 2500,
        'opening_balance': 1000,
        'entries': [
          {'date': '2026-12-01', 'type': 'sale', 'debit': 4000, 'credit': 0, 'balance': 5000},
          {'date': '2026-12-02', 'type': 'recovery', 'debit': 0, 'credit': 2500, 'balance': 2500},
        ],
      },
    );

    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });
}
