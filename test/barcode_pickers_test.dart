import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/data/resource_repository.dart';
import 'package:suitflow_app/core/l10n/app_strings.dart';
import 'package:suitflow_app/features/modules/domain/field_spec.dart';
import 'package:suitflow_app/features/modules/domain/form_body.dart';
import 'package:suitflow_app/features/modules/presentation/sale_items_picker.dart';
import 'package:suitflow_app/features/modules/presentation/suit_picker.dart';

import 'support/fakes.dart';

Widget _app(Widget home, {ResourceRepository? resources}) => ProviderScope(
      overrides: [
        if (resources != null)
          resourceRepositoryProvider.overrideWithValue(resources),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppStrings.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: home)),
      ),
    );

class _SuitHost extends StatefulWidget {
  const _SuitHost({required this.onValue});

  final ValueChanged<Object?> onValue;

  @override
  State<_SuitHost> createState() => _SuitHostState();
}

class _SuitHostState extends State<_SuitHost> {
  Object? value;

  @override
  Widget build(BuildContext context) => SuitPicker(
        label: 'Suits',
        value: value,
        barcodesEnabled: false,
        onChanged: (next) {
          setState(() => value = next);
          widget.onValue(next);
        },
      );
}

class _ReturnHost extends StatefulWidget {
  const _ReturnHost({required this.onValue, this.scan = false});

  final ValueChanged<Set<int>> onValue;
  final bool scan;

  @override
  State<_ReturnHost> createState() => _ReturnHostState();
}

class _ReturnHostState extends State<_ReturnHost> {
  Set<int> selected = {};

  @override
  Widget build(BuildContext context) => SaleItemsPicker(
        label: 'Suits to return',
        scanEnabled: widget.scan,
        selected: selected,
        items: const [
          {'id': 11, 'barcode': 'A1', 'product': 'Two piece', 'price': 9000, 'returned': false},
          {'id': 12, 'barcode': 'A2', 'product': 'Two piece', 'price': 9000, 'returned': true},
          {'id': 13, 'barcode': 'A3', 'product': 'Waistcoat', 'price': 3000, 'returned': false},
        ],
        onChanged: (next) {
          setState(() => selected = next);
          widget.onValue(next);
        },
      );
}

void main() {
  testWidgets('suits can be ticked from the stock list, many at once', (
    tester,
  ) async {
    Object? last;
    final resources = FakeResourceRepository(
      lists: {
        'stock-items': [
          {'id': 1, 'barcode': 'S-1', 'product': {'id': 3, 'name': 'Two piece'}},
          {'id': 2, 'barcode': 'S-2', 'product': {'id': 3, 'name': 'Two piece'}},
          {'id': 3, 'barcode': 'S-3', 'product': {'id': 3, 'name': 'Two piece'}},
        ],
      },
    );
    await tester.pumpWidget(
      _app(_SuitHost(onValue: (v) => last = v), resources: resources),
    );

    // The list option is there even when the business has no barcodes.
    await tester.tap(find.byKey(const Key('suit-list')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('suit-item-1')));
    await tester.tap(find.byKey(const Key('suit-item-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('suit-list-add')));
    await tester.pumpAndSettle();

    expect(find.text('2 suits'), findsOneWidget);
    expect(find.byKey(const Key('suit-picked-1')), findsOneWidget);
    expect(find.byKey(const Key('suit-picked-2')), findsNothing);
    final items = (last as Map)['items'] as List;
    expect(items.map((i) => (i as Map)['id']), [1, 3]);
    expect(resources.listQueries.last['status'], 'in_warehouse');
  });

  test('ticked suits are sent as stock_item_ids, once', () {
    const field = FieldSpec('suit_selection', type: FieldType.suitPicker);
    final body = FormBody.build([field], {
      'suit_selection': {
        'lines': <Object?>[],
        'barcodes': ['S-1', 'S-9'],
        'items': [
          {'id': 1, 'barcode': 'S-1'},
          {'id': 3, 'barcode': 'S-3'},
        ],
      },
    }, isVisible: (_) => true);
    expect(body['stock_item_ids'], [1, 3]);
    expect(body['barcodes'], ['S-9']);
  });

  testWidgets('a return lists the sale suits; returned ones are locked', (
    tester,
  ) async {
    Set<int> last = {};
    await tester.pumpWidget(_app(_ReturnHost(onValue: (v) => last = v)));

    expect(find.byKey(const Key('return-scan')), findsNothing);
    expect(find.text('Already returned'), findsOneWidget);

    await tester.tap(find.byKey(const Key('return-item-11')));
    await tester.tap(find.byKey(const Key('return-item-12')));
    await tester.pumpAndSettle();
    expect(last, {11});
    expect(find.text('1 chosen'), findsOneWidget);

    await tester.tap(find.byKey(const Key('return-select-all')));
    await tester.pumpAndSettle();
    expect(last, {11, 13});
  });

  testWidgets('the scan button shows when the business uses barcodes', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_ReturnHost(onValue: (_) {}, scan: true)));
    expect(find.byKey(const Key('return-scan')), findsOneWidget);
  });

  test('return ids are sent as a list of numbers', () {
    const field = FieldSpec('sale_item_ids', type: FieldType.saleItems);
    final body = FormBody.build(
      [field],
      {'sale_item_ids': [11, 13]},
      isVisible: (_) => true,
    );
    expect(body['sale_item_ids'], [11, 13]);
  });
}
