import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/app.dart';
import 'package:suitflow_app/features/modules/domain/report_model.dart';

import 'support/fakes.dart';

void main() {
  final sales = {
    'from': '2026-12-01',
    'to': '2026-12-05',
    'totals': {'count': 3, 'total': 12000},
    'by_day': [
      {'day': '2026-12-01', 'count': 1, 'total': 4000},
      {'day': '2026-12-02', 'count': 2, 'total': 8000},
    ],
  };

  Future<void> openReport(
    WidgetTester tester,
    FakeResourceRepository resources,
    FakePdfOutput pdf,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakeOverrides(
          FakeAuthRepository(user: userWith(const ['reports.view'])),
          FakeTokenStorage('saved'),
          resources,
          pdf,
        ),
        child: const SuitFlowApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('section-reports')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-sales_report')));
    await tester.pumpAndSettle();
  }

  testWidgets('a report shows figure cards and a chart, not a table', (
    tester,
  ) async {
    await openReport(
      tester,
      FakeResourceRepository(records: {'reports/sales': sales}),
      FakePdfOutput(),
    );

    expect(find.byType(Table), findsNothing);
    expect(find.byKey(const Key('report-figure-total')), findsOneWidget);
    expect(find.byKey(const Key('report-tape')), findsOneWidget);
    expect(find.text('12,000'), findsOneWidget);
    expect(find.text('8,000'), findsOneWidget);
  });

  testWidgets('a list of names without dates is drawn as ranked bars', (
    tester,
  ) async {
    await openReport(
      tester,
      FakeResourceRepository(
        records: {
          'reports/sales': {
            'by_product': [
              {'name': 'Wash and wear', 'suits': 4, 'amount': 18000},
              {'name': 'Cotton', 'suits': 2, 'amount': 9000},
            ],
          },
        },
      ),
      FakePdfOutput(),
    );

    expect(find.byKey(const Key('report-ranks')), findsOneWidget);
    expect(find.text('18,000'), findsWidgets);
  });

  testWidgets('the date filter reloads the report for that range', (
    tester,
  ) async {
    final resources = FakeResourceRepository(records: {'reports/sales': sales});
    await openReport(tester, resources, FakePdfOutput());

    await tester.tap(find.byKey(const Key('filter-this_month')));
    await tester.pumpAndSettle();

    expect(resources.getQueries.last['from'], isNotNull);
    expect(resources.getQueries.last['to'], isNotNull);
  });

  testWidgets('the PDF button prints the report', (tester) async {
    final pdf = FakePdfOutput();
    await openReport(
      tester,
      FakeResourceRepository(records: {'reports/sales': sales}),
      pdf,
    );

    await tester.tap(find.byKey(const Key('report-pdf')));
    await tester.pumpAndSettle();

    expect(pdf.shown, hasLength(1));
    expect(ascii.decode(pdf.shown.single.bytes.sublist(0, 4)), '%PDF');
  });

  test('a report splits into figures and tables, hiding ids and dates', () {
    final blocks = buildReportBlocks({
      'from': '2026-12-01',
      'total': 5,
      'totals': {'count': 3},
      'rows': [
        {'id': 1, 'customer_id': 9, 'name': 'A', 'amount': 100},
      ],
    });

    expect(blocks, hasLength(3));
    expect((blocks[0] as FiguresBlock).rows.single.key, 'total');
    expect((blocks[1] as FiguresBlock).titleKey, 'totals');
    final table = blocks[2] as TableBlock;
    expect(table.columns, ['name', 'amount']);
  });
}
