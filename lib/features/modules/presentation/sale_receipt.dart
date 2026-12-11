import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pdf/pdf_output.dart';
import '../../../core/pdf/receipt_pdf.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../business/data/pdf_brand_loader.dart';

/// Builds the receipt of a sale (as the API returns it, with its items) and
/// opens the print sheet.
Future<void> printSaleReceipt(
  WidgetRef ref,
  Map<String, dynamic> sale,
  ReceiptLayout layout,
) async {
  final grouped = <String, ReceiptLine>{};
  for (final line in (sale['items'] as List? ?? const [])) {
    if (line is! Map) continue;
    final name = '${line['product'] ?? line['barcode'] ?? ''}';
    final price = (line['price'] as num?)?.toInt() ?? 0;
    final key = '$name|$price';
    final old = grouped[key];
    grouped[key] = ReceiptLine(
      name: name,
      quantity: (old?.quantity ?? 0) + 1,
      unitPrice: price,
    );
  }
  final customer = sale['customer'];
  final data = ReceiptData(
    business: ref.read(authControllerProvider).value?.businessName ?? '',
    number: '${sale['id'] ?? ''}',
    date: '${sale['sold_on'] ?? ''}',
    customer: customer is Map ? '${customer['name'] ?? ''}' : null,
    paymentType: sale['payment_type'] as String?,
    lines: grouped.values.toList(),
    subtotal: (sale['subtotal'] as num?)?.toInt() ?? 0,
    discount: (sale['discount'] as num?)?.toInt() ?? 0,
    total: (sale['total'] as num?)?.toInt() ?? 0,
    paid: (sale['paid'] as num?)?.toInt() ?? 0,
    note: sale['note'] as String?,
    brand: await loadPdfBrand(ref),
  );
  final bytes = await buildReceiptPdf(data, layout: layout);
  await ref.read(pdfOutputProvider).show(bytes, 'receipt-${sale['id']}.pdf');
}
