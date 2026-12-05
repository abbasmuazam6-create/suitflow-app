import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/data/resource_repository.dart';
import 'package:suitflow_app/core/l10n/app_strings.dart';
import 'package:suitflow_app/features/modules/domain/barcode_range.dart';
import 'package:suitflow_app/features/modules/domain/field_spec.dart';
import 'package:suitflow_app/features/modules/domain/form_body.dart';
import 'package:suitflow_app/features/modules/presentation/suit_picker.dart';

import 'support/fakes.dart';

class _Host extends StatefulWidget {
  const _Host({required this.barcodes, required this.onValue});

  final bool barcodes;
  final ValueChanged<Object?> onValue;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? value;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: SuitPicker(
          label: 'Suits',
          value: value,
          barcodesEnabled: widget.barcodes,
          onChanged: (next) {
            setState(() => value = next);
            widget.onValue(next);
          },
        ),
      ),
    );
  }
}

Future<void> pumpPicker(
  WidgetTester tester, {
  bool barcodes = true,
  required ValueChanged<Object?> onValue,
}) async {
  final resources = FakeResourceRepository(
    lists: {
      'products': [
        {'id': 3, 'name': 'Two piece', 'selling_price': 9000},
        {'id': 4, 'name': 'Waistcoat', 'selling_price': 3000},
      ],
    },
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [resourceRepositoryProvider.overrideWithValue(resources)],
      child: MaterialApp(
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppStrings.supportedLocales,
        home: _Host(barcodes: barcodes, onValue: onValue),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> addTwoPiece(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('suit-add-product')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('product-3')));
  await tester.pumpAndSettle();
}

void main() {
  group('SuitPicker', () {
    testWidgets('barcode tools are hidden when the business has no barcodes', (
      tester,
    ) async {
      await pumpPicker(tester, barcodes: false, onValue: (_) {});

      expect(find.byKey(const Key('suit-add-product')), findsOneWidget);
      expect(find.byKey(const Key('suit-scan')), findsNothing);
      expect(find.byKey(const Key('suit-range')), findsNothing);
      expect(find.byKey(const Key('suit-type')), findsNothing);
    });

    testWidgets('barcode tools show when the business uses barcodes', (
      tester,
    ) async {
      await pumpPicker(tester, onValue: (_) {});

      expect(find.byKey(const Key('suit-scan')), findsOneWidget);
      expect(find.byKey(const Key('suit-range')), findsOneWidget);
      expect(find.byKey(const Key('suit-type')), findsOneWidget);
    });

    testWidgets('choosing a product and a quantity', (tester) async {
      Object? last;
      await pumpPicker(tester, onValue: (v) => last = v);

      await addTwoPiece(tester);
      expect(find.text('Two piece'), findsOneWidget);
      expect(find.text('1 suits'), findsOneWidget);

      await tester.tap(find.byKey(const Key('suit-plus-0')));
      await tester.pumpAndSettle();
      expect(find.text('2 suits'), findsOneWidget);

      await tester.tap(find.byKey(const Key('suit-qty-0')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('quantity-input')), '40');
      await tester.tap(find.byKey(const Key('quantity-ok')));
      await tester.pumpAndSettle();

      expect(find.text('40 suits'), findsOneWidget);
      final lines = (last as Map)['lines'] as List;
      expect((lines.single as Map)['product_id'], 3);
      expect((lines.single as Map)['quantity'], 40);
    });

    testWidgets('the same product is added once and counted up', (tester) async {
      await pumpPicker(tester, onValue: (_) {});

      await addTwoPiece(tester);
      await addTwoPiece(tester);

      expect(find.byKey(const Key('suit-line-0')), findsOneWidget);
      expect(find.byKey(const Key('suit-line-1')), findsNothing);
      expect(find.text('2 suits'), findsOneWidget);
    });

    testWidgets('taking the quantity to zero removes the line', (tester) async {
      await pumpPicker(tester, onValue: (_) {});

      await addTwoPiece(tester);
      await tester.tap(find.byKey(const Key('suit-minus-0')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('suit-line-0')), findsNothing);
    });

    testWidgets('a range of codes is filled in from two codes', (tester) async {
      Object? last;
      await pumpPicker(tester, onValue: (v) => last = v);

      await tester.tap(find.byKey(const Key('suit-range')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('range-from')), 'SF000008');
      await tester.enterText(find.byKey(const Key('range-to')), 'SF000011');
      await tester.tap(find.byKey(const Key('range-ok')));
      await tester.pumpAndSettle();

      expect((last as Map)['barcodes'], [
        'SF000008',
        'SF000009',
        'SF000010',
        'SF000011',
      ]);
      expect(find.text('4 suits'), findsOneWidget);
    });

    testWidgets('a backwards range is refused', (tester) async {
      Object? last;
      await pumpPicker(tester, onValue: (v) => last = v);

      await tester.tap(find.byKey(const Key('suit-range')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('range-from')), 'SF000011');
      await tester.enterText(find.byKey(const Key('range-to')), 'SF000008');
      await tester.tap(find.byKey(const Key('range-ok')));
      await tester.pumpAndSettle();

      expect(last, isNull);
      expect(find.text('These two codes do not make a range.'), findsOneWidget);
    });

    testWidgets('codes can be pasted and are not counted twice', (tester) async {
      Object? last;
      await pumpPicker(tester, onValue: (v) => last = v);

      await tester.tap(find.byKey(const Key('suit-type')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('codes-input')), 'A1, A2 A3');
      await tester.tap(find.byKey(const Key('codes-ok')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('suit-type')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('codes-input')), 'A3 A4');
      await tester.tap(find.byKey(const Key('codes-ok')));
      await tester.pumpAndSettle();

      expect((last as Map)['barcodes'], ['A1', 'A2', 'A3', 'A4']);
    });
  });

  group('barcode ranges', () {
    test('keep the zero padding', () {
      expect(expandBarcodeRange('SF0009', 'SF0011'), ['SF0009', 'SF0010', 'SF0011']);
    });

    test('a single code is a range of one', () {
      expect(expandBarcodeRange('B-7', 'B-7'), ['B-7']);
    });

    test('different prefixes, backwards or huge ranges are refused', () {
      expect(expandBarcodeRange('SF1', 'XX3'), isNull);
      expect(expandBarcodeRange('SF9', 'SF3'), isNull);
      expect(expandBarcodeRange('SF1', 'SF5000'), isNull);
      expect(expandBarcodeRange('abc', 'abd'), isNull);
    });
  });

  group('suit selection in the request', () {
    const field = FieldSpec('suit_selection', type: FieldType.suitPicker);

    test('is sent as lines and barcodes next to the other fields', () {
      final body = FormBody.build(
        const [FieldSpec('note'), field],
        {
          'note': 'x',
          'suit_selection': {
            'lines': [
              {'product_id': 3, 'name': 'Two piece', 'quantity': 5},
              {'product_id': 4, 'name': 'Zero', 'quantity': 0},
            ],
            'barcodes': ['A1', ' '],
          },
        },
        isVisible: (_) => true,
      );

      expect(body, {
        'note': 'x',
        'lines': [
          {'product_id': 3, 'quantity': 5},
        ],
        'barcodes': ['A1'],
      });
    });

    test('an empty selection counts as nothing entered', () {
      expect(
        FormBody.convert(field, {'lines': <Object?>[], 'barcodes': <Object?>[]}),
        isNull,
      );
    });
  });
}
