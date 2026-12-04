import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/utils/format.dart';
import 'package:suitflow_app/features/modules/domain/field_spec.dart';
import 'package:suitflow_app/features/modules/domain/form_body.dart';

void main() {
  group('FormBody', () {
    test('splits barcodes typed with commas, spaces and new lines', () {
      expect(
        FormBody.splitList('SF000001, SF000002\nSF000003  ;SF000004'),
        ['SF000001', 'SF000002', 'SF000003', 'SF000004'],
      );
    });

    test('keeps only the numbers in an id list', () {
      expect(FormBody.splitInts('4, x, 9 12'), [4, 9, 12]);
    });

    test('converts typed values by field type', () {
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.money), ' 250 '), 250);
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.money), ''), isNull);
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.text), '  hi '), 'hi');
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.lookup), '7'), 7);
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.flag), true), true);
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.textList), 'A B'), ['A', 'B']);
      expect(FormBody.convert(const FieldSpec('a', type: FieldType.multiLookup), <int>[]), isNull);
    });

    test('builds nested bodies from dotted keys', () {
      final body = <String, dynamic>{};
      FormBody.setPath(body, 'items.0.product_id', 3);
      FormBody.setPath(body, 'items.0.quantity', '2.5');
      expect(body, {
        'items': [
          {'product_id': 3, 'quantity': '2.5'},
        ],
      });
    });

    test('skips hidden and empty fields', () {
      const fields = [
        FieldSpec('name'),
        FieldSpec('discount', type: FieldType.money),
        FieldSpec('note'),
      ];
      final body = FormBody.build(
        fields,
        {'name': 'Ali', 'discount': '100', 'note': ''},
        isVisible: (field) => field.key != 'discount',
      );
      expect(body, {'name': 'Ali'});
    });
  });

  group('format', () {
    test('groups thousands and keeps the sign', () {
      expect(formatAmount(1250000), '1,250,000');
      expect(formatAmount(-4500), '-4,500');
      expect(formatAmount(12), '12');
    });

    test('recognises money fields but not counts', () {
      expect(looksLikeMoney('total'), isTrue);
      expect(looksLikeMoney('customers_owing'), isFalse);
      expect(looksLikeMoney('items_count'), isFalse);
    });

    test('writes dates the way the API expects', () {
      expect(isoDate(DateTime(2026, 3, 7)), '2026-03-07');
    });
  });
}
