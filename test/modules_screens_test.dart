import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/app.dart';
import 'package:suitflow_app/core/network/api_exception.dart';

import 'support/fakes.dart';

Future<void> openHome(
  WidgetTester tester, {
  required FakeResourceRepository resources,
  required List<String> permissions,
  Map<String, bool> features = const {},
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeOverrides(
        FakeAuthRepository(user: userWith(permissions, features: features)),
        FakeTokenStorage('saved'),
        resources,
      ),
      child: const SuitFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final customers = {
    'customers': [
      {'id': 1, 'name': 'Bashir', 'phone': '0301', 'balance': 2500},
    ],
  };

  testWidgets('a tile opens the list with its records', (tester) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(lists: customers),
      permissions: const ['customers.view'],
    );

    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();

    expect(find.text('Bashir'), findsOneWidget);
    expect(find.textContaining('2,500'), findsOneWidget);
    expect(find.byKey(const Key('module-add')), findsNothing);
  });

  testWidgets('an empty list says so', (tester) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(),
      permissions: const ['customers.view'],
    );

    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();

    expect(find.text('Nothing here yet.'), findsOneWidget);
  });

  testWidgets('adding a record sends the form to the API', (tester) async {
    final resources = FakeResourceRepository(lists: customers);
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view', 'customers.manage'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field-name')), '  Ali ');
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();

    expect(resources.sent, hasLength(1));
    expect(resources.sent.single.method, 'POST');
    expect(resources.sent.single.path, 'customers');
    expect(resources.sent.single.body, {'name': 'Ali'});
    expect(find.byKey(const Key('module-add')), findsOneWidget);
  });

  testWidgets('required fields are checked before sending', (tester) async {
    final resources = FakeResourceRepository();
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view', 'customers.manage'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();

    expect(find.text('This is required.'), findsOneWidget);
    expect(resources.sent, isEmpty);
  });

  testWidgets('server errors are shown next to the field', (tester) async {
    final resources = FakeResourceRepository(
      error: const ApiException(
        'The given data was invalid.',
        statusCode: 422,
        errors: {
          'name': ['That name is taken.'],
        },
      ),
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view', 'customers.manage'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field-name')), 'Ali');
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();

    expect(find.text('That name is taken.'), findsOneWidget);
  });

  testWidgets('the detail shows actions only to people who may use them', (
    tester,
  ) async {
    final resources = FakeResourceRepository(
      lists: customers,
      records: {
        'customers/1': {'id': 1, 'name': 'Bashir', 'balance': 2500},
      },
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-1')));
    await tester.pumpAndSettle();

    expect(find.text('Balance'), findsWidgets);
    expect(find.byKey(const Key('action-ledger')), findsNothing);
    expect(find.byKey(const Key('detail-edit')), findsNothing);
  });

  testWidgets('a person with account access can open the ledger', (
    tester,
  ) async {
    final resources = FakeResourceRepository(
      lists: customers,
      records: {
        'customers/1': {'id': 1, 'name': 'Bashir', 'balance': 2500},
        'customers/1/ledger': {
          'balance': 2500,
          'opening_balance': 0,
          'entries': [
            {
              'date': '2026-12-01',
              'type': 'sale',
              'id': 9,
              'debit': 4000,
              'credit': 0,
              'note': null,
              'balance': 4000,
            },
          ],
        },
      },
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view', 'accounts.view'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('action-ledger')));
    await tester.pumpAndSettle();

    expect(find.text('Opening balance'), findsOneWidget);
    expect(find.text('Owes you'), findsOneWidget);
    expect(find.text('Sale'), findsOneWidget);
    expect(find.byKey(const Key('ledger-pdf')), findsOneWidget);
    expect(find.byKey(const Key('refresh')), findsOneWidget);
  });

  Future<void> openSalesForm(
    WidgetTester tester,
    Map<String, bool> features,
  ) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(),
      permissions: const ['sales.view_own', 'sales.create', 'sales.discount'],
      features: features,
    );
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();
  }

  testWidgets('the discount field shows while the option is on', (tester) async {
    await openSalesForm(tester, const {});

    expect(find.byKey(const Key('field-discount')), findsOneWidget);
  });

  testWidgets('switching the discount option off hides the field', (
    tester,
  ) async {
    await openSalesForm(tester, const {'discounts': false});

    expect(find.byKey(const Key('field-discount')), findsNothing);
    expect(find.byKey(const Key('field-suit_selection')), findsOneWidget);
    expect(find.byKey(const Key('suit-add-product')), findsOneWidget);
  });

  testWidgets('a tile that holds several modules opens a menu', (tester) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(),
      permissions: const ['inventory.view'],
    );

    await tester.tap(find.byKey(const Key('section-inventory')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('module-stock_items')), findsOneWidget);
    expect(find.byKey(const Key('module-products')), findsOneWidget);
  });

  Future<void> openStock(
    WidgetTester tester,
    FakeResourceRepository resources, {
    Map<String, bool> features = const {},
  }) async {
    await openHome(
      tester,
      resources: resources,
      permissions: const ['inventory.view'],
      features: features,
    );
    await tester.tap(find.byKey(const Key('section-inventory')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-stock_items')));
    await tester.pumpAndSettle();
  }

  final stock = {
    'stock-items': [
      {'id': 1, 'barcode': 'SF-1', 'status': 'in_warehouse', 'selling_price': 4500},
      {'id': 2, 'barcode': 'SF-2', 'status': 'in_warehouse', 'selling_price': 4500},
    ],
  };

  testWidgets('suits can be selected and printed as labels', (tester) async {
    final resources = FakeResourceRepository(
      lists: stock,
      records: {
        'stock-items/labels': {
          'data': [
            {'barcode': 'SF-1', 'product': 'Cotton', 'selling_price': 4500},
            {'barcode': 'SF-2', 'product': 'Cotton', 'selling_price': 4500},
          ],
        },
      },
    );
    await openStock(tester, resources);

    await tester.tap(find.byKey(const Key('select-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('select-all')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.byKey(const Key('print-labels')));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
  });

  testWidgets('label printing is hidden when barcodes are switched off', (
    tester,
  ) async {
    await openStock(
      tester,
      FakeResourceRepository(lists: stock),
      features: const {'barcode_labels': false},
    );

    expect(find.byKey(const Key('select-start')), findsNothing);
  });

  testWidgets('quick filters limit a list by date and by choice', (
    tester,
  ) async {
    final resources = FakeResourceRepository();
    await openHome(
      tester,
      resources: resources,
      permissions: const ['sales.view_all'],
    );
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();
    expect(resources.listQueries.last, isEmpty);

    await tester.tap(find.byKey(const Key('filter-today')));
    await tester.pumpAndSettle();
    final today = resources.listQueries.last;
    expect(today['from'], today['to']);

    await tester.ensureVisible(find.byKey(const Key('filter-payment_type-cash')));
    await tester.tap(find.byKey(const Key('filter-payment_type-cash')));
    await tester.pumpAndSettle();
    expect(resources.listQueries.last['payment_type'], 'cash');
    expect(resources.listQueries.last['from'], isNotNull);

    await tester.ensureVisible(find.byKey(const Key('filter-all')));
    await tester.tap(find.byKey(const Key('filter-all')));
    await tester.pumpAndSettle();
    expect(resources.listQueries.last, isEmpty);
  });

  testWidgets('the refresh button reloads the list', (tester) async {
    final resources = FakeResourceRepository(lists: customers);
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    expect(resources.listCalls, 1);

    await tester.tap(find.byKey(const Key('refresh')));
    await tester.pumpAndSettle();

    expect(resources.listCalls, 2);
  });

  testWidgets('pulling the list down reloads it', (tester) async {
    final resources = FakeResourceRepository(lists: customers);
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(resources.listCalls, 2);
  });

  testWidgets('a new customer can be added from inside the sale form', (
    tester,
  ) async {
    final people = <Map<String, dynamic>>[];
    final resources = FakeResourceRepository(
      lists: {'customers': people},
      onSend: (method, path, body) {
        if (path == 'customers') {
          people.add({'id': 9, 'name': body['name']});
        }
      },
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const [
        'sales.view_own',
        'sales.create',
        'customers.view',
        'customers.manage',
      ],
    );
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('quick-add-customer_id')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field-name')), 'Newcomer');
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();

    expect(resources.sent.single.path, 'customers');
    expect(find.text('Newcomer'), findsOneWidget);
  });

  testWidgets('no add button without permission to create the record', (
    tester,
  ) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(),
      permissions: const ['sales.view_own', 'sales.create', 'customers.view'],
    );
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('quick-add-customer_id')), findsNothing);
  });

  testWidgets('a sale with no customer is walk-in and cash only', (tester) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(lists: customers),
      permissions: const ['sales.view_own', 'sales.create', 'customers.view'],
    );
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();

    const note = 'Walk-in sales are cash only. Choose a customer for credit.';
    expect(find.text(note), findsOneWidget);

    await tester.tap(find.byKey(const Key('field-customer_id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bashir').last);
    await tester.pumpAndSettle();

    expect(find.text(note), findsNothing);
  });

  testWidgets('recoveries offer only customers who owe', (tester) async {
    final resources = FakeResourceRepository(lists: customers);
    await openHome(
      tester,
      resources: resources,
      permissions: const [
        'recoveries.view_own',
        'recoveries.create',
        'customers.view',
        'customers.manage',
      ],
    );
    await tester.tap(find.byKey(const Key('section-recoveries')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();

    expect(
      resources.listQueries.any((q) => q['owing'] == 1),
      isTrue,
    );
    expect(find.byKey(const Key('quick-add-customer_id')), findsNothing);
  });

  testWidgets('every filter chip shows how many records it would list', (
    tester,
  ) async {
    final resources = FakeResourceRepository(
      lists: {
        'sales': [
          {'id': 1, 'customer': {'name': 'Bashir'}, 'total': 100, 'sold_on': '2026-12-01'},
        ],
      },
      counts: {'sales': 7},
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['sales.view_all'],
    );
    await tester.tap(find.byKey(const Key('section-sales')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('filter-all-count')), findsOneWidget);
    expect(find.byKey(const Key('filter-today-count')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('filter-payment_type-cash')));
    expect(
      find.byKey(const Key('filter-payment_type-cash-count')),
      findsOneWidget,
    );
    expect(find.text('7'), findsWidgets);
    expect(
      resources.countQueries.any((q) => q['payment_type'] == 'credit'),
      isTrue,
    );
  });

  testWidgets('the sale form offers save and print only with receipts on', (
    tester,
  ) async {
    await openSalesForm(tester, const {});
    expect(find.byKey(const Key('form-save-print')), findsOneWidget);
  });

  testWidgets('no save and print when receipts are switched off', (
    tester,
  ) async {
    await openSalesForm(tester, const {'sale_receipts': false});
    expect(find.byKey(const Key('form-save')), findsOneWidget);
    expect(find.byKey(const Key('form-save-print')), findsNothing);
  });

  testWidgets('settling up shows what the representative collected and earned', (
    tester,
  ) async {
    final resources = FakeResourceRepository(
      lists: {
        'representatives': [
          {'id': 3, 'name': 'Ali'},
        ],
      },
      records: {
        'representatives/3/account': {
          'collected': {'total': 120000},
          'handed_over': 90000,
          'commission': {'earned': 5000, 'paid': 3000, 'due': 2000},
          'balance': 27000,
        },
      },
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['accounts.view', 'accounts.manage'],
    );
    // Only settlements are open to this person, so the tile opens its list.
    await tester.tap(find.byKey(const Key('section-accounts')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('form-summary')), findsNothing);

    await tester.tap(find.byKey(const Key('field-representative_id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('form-summary')), findsOneWidget);
    expect(find.text('120,000'), findsOneWidget);
    expect(find.text('5,000'), findsOneWidget);
    expect(find.text('2,000'), findsOneWidget);
    expect(find.text('27,000'), findsOneWidget);
  });

  testWidgets('a record can be deleted after confirming', (tester) async {
    final resources = FakeResourceRepository(
      lists: customers,
      records: {
        'customers/1': {'id': 1, 'name': 'Bashir', 'balance': 0},
      },
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view', 'customers.manage'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('detail-delete')));
    await tester.pumpAndSettle();
    expect(resources.sent, isEmpty);
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();

    expect(resources.sent.single.method, 'DELETE');
    expect(resources.sent.single.path, 'customers/1');
    expect(find.byKey(const Key('module-add')), findsOneWidget);
  });

  testWidgets('a record the API refuses to delete stays and says why', (
    tester,
  ) async {
    final resources = FakeResourceRepository(
      lists: customers,
      records: {
        'customers/1': {'id': 1, 'name': 'Bashir', 'balance': 0},
      },
    );
    await openHome(
      tester,
      resources: resources,
      permissions: const ['customers.view', 'customers.manage'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-1')));
    await tester.pumpAndSettle();

    resources.error = const ApiException(
      'The given data was invalid.',
      statusCode: 422,
      errors: {
        'id': ['This record is already used elsewhere, so it cannot be deleted.'],
      },
    );
    await tester.tap(find.byKey(const Key('detail-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();

    expect(find.textContaining('already used elsewhere'), findsOneWidget);
    expect(find.byKey(const Key('detail-delete')), findsOneWidget);
  });

  testWidgets('no delete button for someone who may only view', (tester) async {
    await openHome(
      tester,
      resources: FakeResourceRepository(
        lists: customers,
        records: {
          'customers/1': {'id': 1, 'name': 'Bashir', 'balance': 0},
        },
      ),
      permissions: const ['customers.view'],
    );
    await tester.tap(find.byKey(const Key('section-customers')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('detail-delete')), findsNothing);
  });

  group('deleting records that move stock', () {
    final purchases = {
      'purchases': [
        {'id': 1, 'reference': 'INV-9', 'supplier': {'id': 1, 'name': 'Noor'}, 'total': 12000, 'due': 0, 'purchased_on': '2026-12-01'},
      ],
    };

    Future<FakeResourceRepository> openPurchase(
      WidgetTester tester,
      Map<String, dynamic> impact,
    ) async {
      final resources = FakeResourceRepository(
        lists: purchases,
        records: {
          'purchases/1': {'id': 1, 'reference': 'INV-9', 'supplier': {'id': 1, 'name': 'Noor'}, 'total': 12000, 'due': 0, 'purchased_on': '2026-12-01'},
          'purchases/1/impact': impact,
        },
      );
      await openHome(
        tester,
        resources: resources,
        permissions: const ['purchases.view', 'purchases.create'],
      );
      await tester.tap(find.byKey(const Key('section-purchases')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('row-1')));
      await tester.pumpAndSettle();
      return resources;
    }

    testWidgets('the dialog lists what will change before deleting', (tester) async {
      final resources = await openPurchase(tester, {
        'can_delete': true,
        'blockers': <String>[],
        'effects': ['2 suit(s) are removed from the warehouse.', 'Noor account goes down by 7,000.'],
      });

      await tester.tap(find.byKey(const Key('detail-delete')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delete-effect')), findsNWidgets(2));
      expect(find.textContaining('removed from the warehouse'), findsOneWidget);
      expect(resources.sent, isEmpty);

      await tester.tap(find.byKey(const Key('confirm-delete')));
      await tester.pumpAndSettle();

      expect(resources.sent.single.method, 'DELETE');
      expect(resources.sent.single.path, 'purchases/1');
      expect(find.byKey(const Key('effects-toast')), findsOneWidget);
      expect(find.textContaining('account goes down'), findsOneWidget);
    });

    testWidgets('a blocked delete shows why and offers no delete button', (tester) async {
      final resources = await openPurchase(tester, {
        'can_delete': false,
        'blockers': ['Suit SF000001 is no longer in the warehouse.'],
        'effects': ['2 suit(s) are removed from the warehouse.'],
      });

      await tester.tap(find.byKey(const Key('detail-delete')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delete-blocker')), findsOneWidget);
      expect(find.byKey(const Key('confirm-delete')), findsNothing);
      expect(resources.sent, isEmpty);
    });

    testWidgets('editing offers only the safe fields', (tester) async {
      final resources = await openPurchase(tester, {'can_delete': true});

      await tester.tap(find.byKey(const Key('detail-edit')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('field-reference')), findsOneWidget);
      expect(find.byKey(const Key('field-purchased_on')), findsOneWidget);
      expect(find.byKey(const Key('field-supplier_id')), findsNothing);
      expect(resources.sent, isEmpty);
    });
  });
}
