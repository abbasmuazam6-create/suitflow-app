import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/app.dart';

import 'support/fakes.dart';

Future<void> openHome(
  WidgetTester tester,
  FakeResourceRepository resources,
  List<String> permissions,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeOverrides(
        FakeAuthRepository(user: userWith(permissions)),
        FakeTokenStorage('saved'),
        resources,
      ),
      child: const SuitFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final data = {
    'sales': {
      'today': {'count': 2, 'total': 7500},
      'month': {'count': 9, 'total': 54000},
      'week': [
        for (var d = 1; d <= 7; d++)
          {'date': '2026-12-0$d', 'count': 1, 'total': d * 1000},
      ],
      'payment_split': {'cash': 30000, 'credit': 24000},
      'top_products': [
        {'product_id': 1, 'name': 'Wash and wear', 'suits': 5, 'revenue': 25000},
      ],
      'recent': [
        {'id': 1, 'customer': 'Bashir', 'total': 4500, 'sold_on': '2026-12-05'},
      ],
    },
    'stock': {'in_warehouse': 40, 'with_representative': 12},
    'stock_value': {'in_warehouse': 180000, 'with_representative': 54000},
    'receivable': {
      'total': 12000,
      'customers_owing': 3,
      'top': [
        {'id': 1, 'name': 'Bashir', 'balance': 8000},
      ],
    },
  };

  testWidgets('the home screen shows the figures the API sent', (tester) async {
    await openHome(
      tester,
      FakeResourceRepository(records: {'dashboard': data}),
      const ['sales.view_all', 'inventory.view', 'accounts.view'],
    );

    expect(find.text('PKR 7,500'), findsOneWidget);
    expect(find.byKey(const Key('stat-sales-month')), findsOneWidget);
    expect(find.text('PKR 54,000'), findsWidgets);
    expect(find.byKey(const Key('stat-receivable')), findsOneWidget);
    expect(find.byKey(const Key('stat-warehouse')), findsOneWidget);
    expect(find.text('PKR 180,000'), findsWidgets);
  });

  testWidgets('the finished suits card shows counts and PKR value', (
    tester,
  ) async {
    final withProduction = {
      ...data,
      'stock': {'in_warehouse': 40, 'with_representative': 12, 'sold': 30},
      'production': {
        'open_batches': 1,
        'planned_suits': 20,
        'finished_total': 90,
        'finished_month': 25,
      },
    };
    await openHome(
      tester,
      FakeResourceRepository(records: {'dashboard': withProduction}),
      const ['sales.view_all', 'inventory.view', 'production.view'],
    );

    expect(find.byKey(const Key('suits-card')), findsOneWidget);
    expect(find.text('52 ready to sell'), findsOneWidget);
    expect(find.text('PKR 234,000'), findsOneWidget);
    expect(find.textContaining('25 made this month'), findsOneWidget);
    expect(find.textContaining('90 made in all'), findsOneWidget);
  });

  testWidgets('home shows plain figures instead of a bar chart', (tester) async {
    await openHome(
      tester,
      FakeResourceRepository(records: {'dashboard': data}),
      const ['sales.view_all', 'inventory.view', 'accounts.view'],
    );

    expect(find.byKey(const Key('hero-yesterday')), findsOneWidget);
    expect(find.text('PKR 6,000'), findsOneWidget);
    expect(find.byKey(const Key('hero-week-total')), findsOneWidget);
    expect(find.text('PKR 28,000'), findsOneWidget);
    expect(find.byKey(const Key('hero-month')), findsOneWidget);
  });

  testWidgets('blocks the person may not see are left out', (tester) async {
    await openHome(
      tester,
      FakeResourceRepository(records: {'dashboard': {'customers': {'total': 4}}}),
      const ['customers.view'],
    );

    expect(find.byKey(const Key('stat-customers')), findsOneWidget);
    expect(find.byKey(const Key('hero-total')), findsNothing);
    expect(find.byKey(const Key('stat-receivable')), findsNothing);
  });

  testWidgets('the refresh button reloads the dashboard', (tester) async {
    final resources = FakeResourceRepository(records: {'dashboard': data});
    await openHome(tester, resources, const ['sales.view_all']);
    final before = resources.getCalls;

    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pumpAndSettle();

    expect(resources.getCalls, before + 1);
  });

  testWidgets('quick actions open a new record form', (tester) async {
    await openHome(
      tester,
      FakeResourceRepository(),
      const ['sales.view_own', 'sales.create'],
    );

    expect(find.byKey(const Key('quick-sales')), findsOneWidget);
    await tester.tap(find.byKey(const Key('quick-sales')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('field-suit_selection')), findsOneWidget);
  });

  testWidgets('the bottom bar lists only the groups the person may open', (
    tester,
  ) async {
    await openHome(
      tester,
      FakeResourceRepository(),
      const ['sales.view_own', 'inventory.view'],
    );

    expect(find.byKey(const Key('nav-home')), findsOneWidget);
    expect(find.byKey(const Key('nav-sell')), findsOneWidget);
    expect(find.byKey(const Key('nav-stock')), findsOneWidget);
    expect(find.byKey(const Key('nav-money')), findsNothing);
    expect(find.byKey(const Key('nav-more')), findsNothing);

    await tester.tap(find.byKey(const Key('nav-stock')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hub-inventory')), findsOneWidget);
    expect(find.byKey(const Key('hub-sales')), findsNothing);
  });
}
