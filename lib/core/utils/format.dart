/// Whole-number amount with thousands separators, e.g. 1250000 -> 1,250,000.
/// Money is held as integer units everywhere; there are no floats.
String formatAmount(num value) {
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return value < 0 ? '-$buffer' : '$buffer';
}

/// "stock_items" -> "Stock items", for keys that have no translation.
String humanize(String key) {
  final text = key.replaceAll('_', ' ').trim();
  if (text.isEmpty) return text;
  return '${text[0].toUpperCase()}${text.substring(1)}';
}

/// Today as yyyy-mm-dd, the date format the API uses.
String todayIso() => isoDate(DateTime.now());

String isoDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

/// Keys whose whole-number values are amounts of money.
bool looksLikeMoney(String key) {
  const tokens = [
    'total',
    'paid',
    'due',
    'balance',
    'amount',
    'price',
    'cost',
    'subtotal',
    'discount',
    'limit',
    'value',
    'earned',
    'refund',
    'credit',
    'sales',
    'revenue',
    'profit',
    'expenses',
    'commission',
    'collected',
    'handed_over',
    'cash_received',
    'returns',
    'write_offs',
  ];
  const notMoney = ['count', 'customers_owing', 'quantity', 'items', 'suits'];
  if (notMoney.any(key.contains)) return false;
  return tokens.any(key.contains);
}
