import 'field_spec.dart';

/// Turns what was typed into the JSON the API expects. Pure functions, so
/// they are easy to test.
abstract final class FormBody {
  /// Splits barcodes typed with commas, spaces or new lines.
  static List<String> splitList(String text) {
    return text
        .split(RegExp(r'[\s,;]+'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
  }

  static List<int> splitInts(String text) {
    return [
      for (final part in splitList(text))
        if (int.tryParse(part) != null) int.parse(part),
    ];
  }

  /// The value to send for [field], or null when nothing was entered.
  static Object? convert(FieldSpec field, Object? raw) {
    if (raw == null) return null;
    switch (field.type) {
      case FieldType.flag:
        return raw is bool ? raw : null;
      case FieldType.lookup:
        return raw is int ? raw : int.tryParse('$raw');
      case FieldType.multiLookup:
        return raw is List && raw.isNotEmpty ? raw : null;
      case FieldType.integer:
      case FieldType.money:
        final text = '$raw'.trim();
        return text.isEmpty ? null : int.tryParse(text);
      case FieldType.textList:
        final list = splitList('$raw');
        return list.isEmpty ? null : list;
      case FieldType.intList:
        final list = splitInts('$raw');
        return list.isEmpty ? null : list;
      case FieldType.saleItems:
        final ids = raw is Iterable ? [for (final id in raw) if (id is int) id] : <int>[];
        return ids.isEmpty ? null : ids;
      case FieldType.suitPicker:
        if (raw is! Map) return null;
        final lines = [
          for (final line in (raw['lines'] as List? ?? const []))
            if (line is Map && (line['quantity'] as int? ?? 0) > 0)
              {'product_id': line['product_id'], 'quantity': line['quantity']},
        ];
        final picked = [
          for (final item in (raw['items'] as List? ?? const []))
            if (item is Map && item['id'] is int) item,
        ];
        final ids = [for (final item in picked) item['id'] as int];
        // A suit that is both ticked and scanned is sent once, by its id.
        final ticked = {for (final item in picked) '${item['barcode']}'};
        final codes = [
          for (final code in (raw['barcodes'] as List? ?? const []))
            if ('$code'.trim().isNotEmpty && !ticked.contains('$code'.trim()))
              '$code'.trim(),
        ];
        if (lines.isEmpty && codes.isEmpty && ids.isEmpty) return null;
        return {
          if (lines.isNotEmpty) 'lines': lines,
          if (codes.isNotEmpty) 'barcodes': codes,
          if (ids.isNotEmpty) 'stock_item_ids': ids,
        };
      case FieldType.text:
      case FieldType.multiline:
      case FieldType.decimal:
      case FieldType.date:
      case FieldType.choice:
        final text = '$raw'.trim();
        return text.isEmpty ? null : text;
    }
  }

  /// Stores [value] in [body] under a dotted [path]; numeric parts make lists:
  /// `items.0.product_id` -> `{items: [{product_id: value}]}`.
  static void setPath(Map<String, dynamic> body, String path, Object? value) {
    final parts = path.split('.');
    Object current = body;
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      final last = i == parts.length - 1;
      final index = int.tryParse(part);
      final nextIsIndex = !last && int.tryParse(parts[i + 1]) != null;

      if (current is Map<String, dynamic>) {
        if (last) {
          current[part] = value;
        } else {
          current = current.putIfAbsent(
            part,
            () => nextIsIndex ? <Object?>[] : <String, dynamic>{},
          );
        }
      } else if (current is List<Object?> && index != null) {
        while (current.length <= index) {
          current.add(last ? null : (nextIsIndex ? <Object?>[] : <String, dynamic>{}));
        }
        if (last) {
          current[index] = value;
        } else {
          current = current[index]!;
        }
      }
    }
  }

  /// Builds the request body from [values] (keyed by field key), skipping
  /// fields that are hidden or empty.
  static Map<String, dynamic> build(
    List<FieldSpec> fields,
    Map<String, Object?> values, {
    required bool Function(FieldSpec field) isVisible,
  }) {
    final body = <String, dynamic>{};
    for (final field in fields) {
      if (!isVisible(field)) continue;
      final value = convert(field, values[field.key]);
      if (value == null) continue;
      if (field.type == FieldType.suitPicker && value is Map<String, Object?>) {
        body.addAll(value);
      } else {
        setPath(body, field.key, value);
      }
    }
    return body;
  }
}
