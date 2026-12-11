import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';

/// A bottom sheet that lists the suits in stock (warehouse or with a
/// representative) so several can be ticked at once. Search narrows the list;
/// "Add" returns every ticked suit (`id`, `barcode`, `product`).
class SuitListSheet extends ConsumerStatefulWidget {
  const SuitListSheet({
    super.key,
    this.selectedIds = const {},
    this.status = 'in_warehouse',
    this.representativeId,
  });

  /// Suits that are already chosen; they start ticked.
  final Set<int> selectedIds;
  final String status;
  final int? representativeId;

  @override
  ConsumerState<SuitListSheet> createState() => _SuitListSheetState();
}

class _SuitListSheetState extends ConsumerState<SuitListSheet> {
  static const _pageSize = 50;

  final List<Map<String, dynamic>> _items = [];
  final Map<int, Map<String, dynamic>> _picked = {};
  late String _status = widget.status;
  String _query = '';
  int _page = 0;
  bool _more = false;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _items.clear();
      _page = 0;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref.read(resourceRepositoryProvider).list(
        'stock-items',
        page: _page + 1,
        query: {
          'per_page': _pageSize,
          'status': _status,
          if (_query.isNotEmpty) 'q': _query,
          if (_status == 'with_representative' && widget.representativeId != null)
            'representative_id': widget.representativeId!,
        },
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _page = page.currentPage;
        _more = page.hasMore;
        _loading = false;
        for (final item in page.items) {
          final id = item['id'];
          if (id is int && widget.selectedIds.contains(id)) {
            _picked.putIfAbsent(id, () => _brief(item));
          }
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  static Map<String, dynamic> _brief(Map<String, dynamic> item) {
    final product = item['product'];
    return {
      'id': item['id'],
      'barcode': item['barcode'],
      'product': product is Map ? product['name'] : null,
    };
  }

  void _toggle(Map<String, dynamic> item, bool on) {
    final id = item['id'] as int;
    setState(() {
      if (on) {
        _picked[id] = _brief(item);
      } else {
        _picked.remove(id);
      }
    });
  }

  void _selectShown() => setState(() {
        for (final item in _items) {
          _picked[item['id'] as int] = _brief(item);
        }
      });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: TextField(
                  key: const Key('suit-list-search'),
                  decoration: InputDecoration(
                    labelText: strings.word('search'),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (text) {
                    _query = text.trim();
                    _load(reset: true);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    for (final status in const [
                      'in_warehouse',
                      'with_representative',
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: AppSpacing.sm,
                        ),
                        child: ChoiceChip(
                          key: Key('suit-status-$status'),
                          label: Text(strings.word(status)),
                          selected: _status == status,
                          onSelected: (_) {
                            _status = status;
                            _load(reset: true);
                          },
                        ),
                      ),
                    const Spacer(),
                    TextButton(
                      key: const Key('suit-list-select-shown'),
                      onPressed: _items.isEmpty ? null : _selectShown,
                      child: Text(strings.word('select_shown')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _failed
                    ? Center(
                        child: TextButton(
                          onPressed: () => _load(reset: true),
                          child: Text(strings.retry),
                        ),
                      )
                    : (_items.isEmpty && !_loading)
                        ? Center(child: Text(strings.word('no_suits')))
                        : ListView(
                            children: [
                              for (final item in _items)
                                CheckboxListTile(
                                  key: Key('suit-item-${item['id']}'),
                                  value: _picked.containsKey(item['id']),
                                  onChanged: (on) => _toggle(item, on ?? false),
                                  title: Text(_title(item)),
                                  subtitle: Text(_subtitle(item)),
                                ),
                              if (_loading)
                                const Padding(
                                  padding: EdgeInsets.all(AppSpacing.md),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (_more)
                                TextButton(
                                  key: const Key('suit-list-more'),
                                  onPressed: () => _load(),
                                  child: Text(strings.word('load_more')),
                                ),
                            ],
                          ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('suit-list-add'),
                    onPressed: _picked.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_picked.values.toList()),
                    child: Text(
                      '${strings.word('add')} (${_picked.length})',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _title(Map<String, dynamic> item) {
    final product = item['product'];
    final name = product is Map ? '${product['name']}' : '';
    final code = '${item['barcode'] ?? ''}';
    return joinParts([name, code.isEmpty ? '#${item['id']}' : code]);
  }

  static String _subtitle(Map<String, dynamic> item) => joinParts([
        '${item['size'] ?? ''}',
        '${item['color'] ?? ''}',
        if (item['selling_price'] is int)
          formatAmount(item['selling_price'] as int),
      ]);
}
