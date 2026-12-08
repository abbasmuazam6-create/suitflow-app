import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/features/modules/domain/field_limits.dart';
import 'package:suitflow_app/features/modules/domain/field_spec.dart';

String typed(List<TextInputFormatter> formatters, String text) {
  var value = const TextEditingValue();
  for (var i = 1; i <= text.length; i++) {
    var next = TextEditingValue(
      text: text.substring(0, i),
      selection: TextSelection.collapsed(offset: i),
    );
    for (final formatter in formatters) {
      next = formatter.formatEditUpdate(value, next);
    }
    value = next;
  }
  return value.text;
}

void main() {
  test('money takes digits only and stops at 13 digits', () {
    final f = FieldLimits.forType(FieldType.money);
    expect(typed(f, '12a,3.4'), '1234');
    expect(typed(f, '12345678901234567'), '1234567890123');
  });

  test('whole numbers stop at 9 digits', () {
    final f = FieldLimits.forType(FieldType.integer);
    expect(typed(f, '12345678901'), '123456789');
  });

  test('a decimal allows one point and three places', () {
    final f = FieldLimits.forType(FieldType.decimal);
    expect(typed(f, '12.3456'), '12.345');
    expect(typed(f, '1.2.3'), '1.2');
    expect(typed(f, 'abc'), '');
  });

  test('text is capped, notes are capped higher', () {
    final text = FieldLimits.forType(FieldType.text);
    final note = FieldLimits.forType(FieldType.multiline);
    expect(typed(text, 'x' * 400).length, FieldLimits.text);
    expect(typed(note, 'x' * 1500).length, FieldLimits.note);
  });
}
