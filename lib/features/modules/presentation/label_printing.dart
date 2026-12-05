import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/resource_repository.dart';
import '../../../core/pdf/label_pdf.dart';
import '../../../core/pdf/pdf_output.dart';

/// Fetches the label details for [ids] (a few hundred at a time, as the API
/// limits one sheet) and opens one PDF sheet of barcode labels to print.
Future<void> printLabels(WidgetRef ref, Iterable<int> ids) async {
  final repo = ref.read(resourceRepositoryProvider);
  final all = ids.toList();
  final labels = <Map<String, dynamic>>[];

  for (var start = 0; start < all.length; start += 200) {
    final chunk = all.skip(start).take(200).join(',');
    final body = await repo.get('stock-items/labels', query: {'ids': chunk});
    final rows = body['data'];
    if (rows is List) {
      labels.addAll(rows.whereType<Map<String, dynamic>>());
    }
  }
  if (labels.isEmpty) return;

  final bytes = await buildLabelsPdf(labels);
  await ref.read(pdfOutputProvider).show(bytes, 'labels.pdf');
}
