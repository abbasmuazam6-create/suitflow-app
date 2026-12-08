import 'package:flutter/services.dart';

import 'field_spec.dart';

/// Ceilings on what can be typed, so a slip of the finger cannot send an
/// absurd value. They match the API's own limits.
abstract final class FieldLimits {
  static const text = 255;
  static const note = 1000;
  static const password = 128;

  /// 9,000,000,000,000 is the largest amount the API accepts: 13 digits.
  static const moneyDigits = 13;
  static const integerDigits = 9;
  static const decimalChars = 12;

  static final _decimal = RegExp(r'^\d{0,8}(\.\d{0,3})?$');

  static List<TextInputFormatter> forType(FieldType type, {bool secret = false}) {
    switch (type) {
      case FieldType.money:
        return [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(moneyDigits),
        ];
      case FieldType.integer:
        return [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(integerDigits),
        ];
      case FieldType.decimal:
        return [
          TextInputFormatter.withFunction(
            (old, value) => value.text.isEmpty || _decimal.hasMatch(value.text)
                ? value
                : old,
          ),
          LengthLimitingTextInputFormatter(decimalChars),
        ];
      case FieldType.multiline:
      case FieldType.textList:
        return [LengthLimitingTextInputFormatter(note)];
      default:
        return [LengthLimitingTextInputFormatter(secret ? password : text)];
    }
  }
}
