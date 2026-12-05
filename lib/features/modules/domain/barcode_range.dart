/// Turns `SF000101` to `SF000150` into the 50 codes in between, so a whole
/// batch can be chosen by typing two codes. Returns null when the two codes do
/// not form a range (different prefixes, no number, backwards, or too long).
List<String>? expandBarcodeRange(String from, String to, {int max = 1000}) {
  final pattern = RegExp(r'^(.*?)(\d+)$');
  final a = pattern.firstMatch(from.trim());
  final b = pattern.firstMatch(to.trim());
  if (a == null || b == null || a.group(1) != b.group(1)) return null;

  final start = int.parse(a.group(2)!);
  final end = int.parse(b.group(2)!);
  if (end < start || end - start + 1 > max) return null;

  final width = a.group(2)!.length;
  return [
    for (var n = start; n <= end; n++)
      '${a.group(1)}${n.toString().padLeft(width, '0')}',
  ];
}
