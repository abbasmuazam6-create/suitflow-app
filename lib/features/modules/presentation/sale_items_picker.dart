import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import 'barcode_scan_screen.dart';

/// Chooses which suits of a sale come back: tick them in the list, or scan
/// their barcodes. Suits that were already returned cannot be ticked.
class SaleItemsPicker extends StatelessWidget {
  const SaleItemsPicker({
    super.key,
    required this.label,
    required this.items,
    required this.selected,
    required this.onChanged,
    required this.scanEnabled,
    this.error,
  });

  final String label;
  final String? error;
  final List<Map<String, dynamic>> items;
  final Set<int> selected;
  final bool scanEnabled;
  final ValueChanged<Set<int>> onChanged;

  static bool _returned(Map<String, dynamic> item) =>
      item['returned'] == true || item['returned'] == 1;

  List<Map<String, dynamic>> get _open =>
      [for (final item in items) if (!_returned(item)) item];

  void _toggle(int id, bool on) =>
      onChanged(on ? {...selected, id} : ({...selected}..remove(id)));

  Future<void> _scan(BuildContext context) async {
    final strings = AppStrings.of(context);
    final codes = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(builder: (_) => const BarcodeScanScreen()),
    );
    if (codes == null) return;
    final byCode = {
      for (final item in _open)
        if ('${item['barcode'] ?? ''}'.isNotEmpty) '${item['barcode']}': item,
    };
    final next = {...selected};
    final missing = <String>[];
    for (final code in codes) {
      final item = byCode[code];
      if (item == null) {
        missing.add(code);
      } else {
        next.add(item['id'] as int);
      }
    }
    onChanged(next);
    if (missing.isNotEmpty && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${strings.word('code_not_in_sale')} ${missing.join(', ')}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final open = _open;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
            Chip(
              key: const Key('return-total'),
              label: Text('${selected.length} ${strings.word('ticked')}'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            if (open.length > 1)
              OutlinedButton.icon(
                key: const Key('return-select-all'),
                icon: const Icon(Icons.select_all),
                label: Text(strings.word('select_all')),
                onPressed: () =>
                    onChanged({for (final item in open) item['id'] as int}),
              ),
            if (scanEnabled)
              OutlinedButton.icon(
                key: const Key('return-scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(strings.word('scan')),
                onPressed: () => _scan(context),
              ),
          ],
        ),
        for (final item in items)
          CheckboxListTile(
            key: Key('return-item-${item['id']}'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: selected.contains(item['id']) && !_returned(item),
            onChanged: _returned(item)
                ? null
                : (on) => _toggle(item['id'] as int, on ?? false),
            title: Text(
              joinParts([
                '${item['product'] ?? ''}',
                '${item['barcode'] ?? ''}',
              ]).ifEmpty('#${item['id']}'),
            ),
            subtitle: Text(
              _returned(item)
                  ? strings.word('already_returned')
                  : (item['price'] is num ? money(item['price']) : ''),
            ),
          ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            error!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ],
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
