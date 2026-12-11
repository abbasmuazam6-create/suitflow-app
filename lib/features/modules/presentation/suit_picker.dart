import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../domain/barcode_range.dart';
import '../domain/form_body.dart';
import '../domain/module_strings.dart';
import 'barcode_scan_screen.dart';
import 'suit_list_sheet.dart';

/// Chooses suits for a sale or a hand-out without typing hundreds of codes:
/// add a product and set how many (the oldest suits are taken), and, only when
/// the business uses barcodes, scan with the camera, give a range or paste.
class SuitPicker extends ConsumerWidget {
  const SuitPicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.barcodesEnabled,
    this.error,
    this.status = 'in_warehouse',
    this.representativeId,
  });

  /// Which suits the list offers first, and (for suits with a representative)
  /// whose.
  final String status;
  final int? representativeId;

  final String label;
  final String? error;
  final Object? value;
  final bool barcodesEnabled;
  final ValueChanged<Map<String, Object?>> onChanged;

  List<Map<String, Object?>> get _lines => [
        if (value is Map)
          for (final line in ((value as Map)['lines'] as List? ?? const []))
            if (line is Map) Map<String, Object?>.from(line),
      ];

  List<String> get _codes => [
        if (value is Map)
          for (final code in ((value as Map)['barcodes'] as List? ?? const []))
            '$code',
      ];

  List<Map<String, Object?>> get _items => [
        if (value is Map)
          for (final item in ((value as Map)['items'] as List? ?? const []))
            if (item is Map) Map<String, Object?>.from(item),
      ];

  int get _total =>
      _lines.fold<int>(0, (sum, l) => sum + (l['quantity'] as int? ?? 0)) +
      _codes.length +
      _items.length;

  void _emit(
    List<Map<String, Object?>> lines,
    List<String> codes, [
    List<Map<String, Object?>>? items,
  ]) =>
      onChanged({'lines': lines, 'barcodes': codes, 'items': items ?? _items});

  Future<void> _pickFromList(BuildContext context) async {
    final picked = await showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SuitListSheet(
        selectedIds: {for (final item in _items) item['id'] as int},
        status: status,
        representativeId: representativeId,
      ),
    );
    if (picked == null) return;
    final byId = {for (final item in _items) item['id'] as int: item};
    for (final item in picked) {
      byId[item['id'] as int] = Map<String, Object?>.from(item);
    }
    _emit(_lines, _codes, byId.values.toList());
  }

  void _setQuantity(int index, int quantity) {
    final lines = _lines;
    if (quantity <= 0) {
      lines.removeAt(index);
    } else {
      lines[index]['quantity'] = quantity.clamp(1, 1000);
    }
    _emit(lines, _codes);
  }

  Future<void> _addProduct(BuildContext context, WidgetRef ref) async {
    final product = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ProductSheet(),
    );
    if (product == null) return;
    final lines = _lines;
    final index = lines.indexWhere((l) => l['product_id'] == product['id']);
    if (index >= 0) {
      lines[index]['quantity'] = ((lines[index]['quantity'] as int?) ?? 0) + 1;
    } else {
      lines.add({
        'product_id': product['id'],
        'name': product['name'],
        'quantity': 1,
      });
    }
    _emit(lines, _codes);
  }

  Future<void> _typeQuantity(BuildContext context, int index) async {
    final strings = AppStrings.of(context);
    final answer = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AskDialog(
        title: strings.field('quantity'),
        okKey: const Key('quantity-ok'),
        fields: [
          _AskField(
            key: const Key('quantity-input'),
            label: strings.field('quantity'),
            initial: '${_lines[index]['quantity']}',
            numeric: true,
          ),
        ],
      ),
    );
    final quantity = int.tryParse((answer?.first ?? '').trim());
    if (quantity != null) _setQuantity(index, quantity);
  }

  Future<void> _scan(BuildContext context) async {
    final codes = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(builder: (_) => BarcodeScanScreen(initial: _codes)),
    );
    if (codes != null) _emit(_lines, codes);
  }

  Future<void> _range(BuildContext context) async {
    final strings = AppStrings.of(context);
    final answer = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AskDialog(
        title: strings.word('range'),
        okKey: const Key('range-ok'),
        fields: [
          _AskField(key: const Key('range-from'), label: strings.word('from_code')),
          _AskField(key: const Key('range-to'), label: strings.word('to_code')),
        ],
      ),
    );
    if (answer == null) return;
    final expanded = expandBarcodeRange(answer[0], answer[1]);
    if (expanded == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.word('range_invalid'))),
        );
      }
      return;
    }
    _emit(_lines, {..._codes, ...expanded}.toList());
  }

  Future<void> _type(BuildContext context) async {
    final strings = AppStrings.of(context);
    final answer = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AskDialog(
        title: strings.word('type_codes'),
        okKey: const Key('codes-ok'),
        fields: [
          _AskField(
            key: const Key('codes-input'),
            label: strings.field('barcodes'),
            lines: 6,
          ),
        ],
      ),
    );
    final typed = FormBody.splitList(answer?.first ?? '');
    if (typed.isNotEmpty) _emit(_lines, {..._codes, ...typed}.toList());
  }

  static String _chipLabel(Map<String, Object?> item) {
    final code = '${item['barcode'] ?? ''}';
    return code.isNotEmpty ? code : '${item['product'] ?? ''} #${item['id']}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final lines = _lines;
    final codes = _codes;
    final items = _items;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
                Chip(
                  key: const Key('suit-total'),
                  label: Text('$_total ${strings.field('suits')}'),
                ),
              ],
            ),
            for (var i = 0; i < lines.length; i++)
              ListTile(
                key: Key('suit-line-$i'),
                contentPadding: EdgeInsets.zero,
                title: Text('${lines[i]['name'] ?? lines[i]['product_id']}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('suit-minus-$i'),
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () =>
                          _setQuantity(i, (lines[i]['quantity'] as int) - 1),
                    ),
                    InkWell(
                      key: Key('suit-qty-$i'),
                      onTap: () => _typeQuantity(context, i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.sm,
                        ),
                        child: Text(
                          '${lines[i]['quantity']}',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ),
                    IconButton(
                      key: Key('suit-plus-$i'),
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () =>
                          _setQuantity(i, (lines[i]['quantity'] as int) + 1),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.tonalIcon(
                  key: const Key('suit-add-product'),
                  icon: const Icon(Icons.add),
                  label: Text(strings.word('add_product')),
                  onPressed: () => _addProduct(context, ref),
                ),
                OutlinedButton.icon(
                  key: const Key('suit-list'),
                  icon: const Icon(Icons.checklist),
                  label: Text(strings.word('pick_from_list')),
                  onPressed: () => _pickFromList(context),
                ),
                if (barcodesEnabled) ...[
                  OutlinedButton.icon(
                    key: const Key('suit-scan'),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(strings.word('scan')),
                    onPressed: () => _scan(context),
                  ),
                  OutlinedButton.icon(
                    key: const Key('suit-range'),
                    icon: const Icon(Icons.linear_scale),
                    label: Text(strings.word('range')),
                    onPressed: () => _range(context),
                  ),
                  OutlinedButton.icon(
                    key: const Key('suit-type'),
                    icon: const Icon(Icons.keyboard_outlined),
                    label: Text(strings.word('type_codes')),
                    onPressed: () => _type(context),
                  ),
                ],
              ],
            ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final item in items.take(12))
                    InputChip(
                      key: Key('suit-picked-${item['id']}'),
                      label: Text(_chipLabel(item)),
                      onDeleted: () => _emit(
                        lines,
                        codes,
                        [...items]..removeWhere((i) => i['id'] == item['id']),
                      ),
                    ),
                  if (items.length > 12)
                    Chip(label: Text('+${items.length - 12}')),
                ],
              ),
            ],
            if (codes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${codes.length} ${strings.word('scanned')}',
                      key: const Key('suit-codes-count'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  TextButton(
                    key: const Key('suit-clear-codes'),
                    onPressed: () => _emit(lines, const []),
                    child: Text(strings.word('clear_all')),
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final code in codes.take(12))
                    InputChip(
                      label: Text(code),
                      onDeleted: () =>
                          _emit(lines, [...codes]..remove(code)),
                    ),
                  if (codes.length > 12)
                    Chip(label: Text('+${codes.length - 12}')),
                ],
              ),
            ],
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
        ),
      ),
    );
  }
}

/// Pick one product from the business's list (searchable).
class _ProductSheet extends ConsumerStatefulWidget {
  const _ProductSheet();

  @override
  ConsumerState<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends ConsumerState<_ProductSheet> {
  late final Future<PagedResult> _products = ref
      .read(resourceRepositoryProvider)
      .list('products', query: const {'per_page': 100});
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: TextField(
                  key: const Key('product-filter'),
                  decoration: InputDecoration(
                    labelText: strings.word('search'),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (text) =>
                      setState(() => _filter = text.trim().toLowerCase()),
                ),
              ),
              Expanded(
                child: FutureBuilder<PagedResult>(
                  future: _products,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = [
                      for (final item in snapshot.data!.items)
                        if ('${item['name']}'.toLowerCase().contains(_filter))
                          item,
                    ];
                    return ListView(
                      children: [
                        for (final item in items)
                          ListTile(
                            key: Key('product-${item['id']}'),
                            title: Text('${item['name']}'),
                            subtitle: item['selling_price'] is int
                                ? Text(formatAmount(item['selling_price'] as int))
                                : null,
                            onTap: () => Navigator.of(context).pop(item),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AskField {
  const _AskField({
    required this.key,
    required this.label,
    this.initial = '',
    this.numeric = false,
    this.lines = 1,
  });

  final Key key;
  final String label;
  final String initial;
  final bool numeric;
  final int lines;
}

/// A small dialog that owns its text controllers, so they are disposed only
/// after the dialog has finished closing.
class _AskDialog extends StatefulWidget {
  const _AskDialog({
    required this.title,
    required this.fields,
    required this.okKey,
  });

  final String title;
  final List<_AskField> fields;
  final Key okKey;

  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  late final List<TextEditingController> _controllers = [
    for (final field in widget.fields)
      TextEditingController(text: field.initial),
  ];

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.fields.length; i++) ...[
              TextField(
                key: widget.fields[i].key,
                controller: _controllers[i],
                autofocus: i == 0,
                minLines: widget.fields[i].lines,
                maxLines: widget.fields[i].lines + 2,
                keyboardType: widget.fields[i].numeric
                    ? TextInputType.number
                    : TextInputType.text,
                decoration: InputDecoration(labelText: widget.fields[i].label),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.word('cancel')),
        ),
        FilledButton(
          key: widget.okKey,
          onPressed: () => Navigator.of(context).pop(
            [for (final controller in _controllers) controller.text],
          ),
          child: Text(strings.word('apply')),
        ),
      ],
    );
  }
}
