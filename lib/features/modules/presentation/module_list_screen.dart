import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/date_ranges.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/filter_bar.dart';
import '../../../core/widgets/pull_to_refresh.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/domain/auth_user.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import 'module_detail_screen.dart';
import 'label_printing.dart';
import '../../../core/pdf/receipt_pdf.dart';
import 'module_form_screen.dart';
import 'sale_receipt.dart';
import '../../business/presentation/business_logo.dart';

/// A searchable, paged list for any module, with an add button when the
/// person may create records.
class ModuleListScreen extends ConsumerStatefulWidget {
  const ModuleListScreen({super.key, required this.module});

  final ModuleConfig module;

  @override
  ConsumerState<ModuleListScreen> createState() => _ModuleListScreenState();
}

class _ModuleListScreenState extends ConsumerState<ModuleListScreen> {
  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String _query = '';
  DateTime? _from;
  DateTime? _to;
  final Map<String, String> _choices = {};
  bool _selecting = false;
  bool _busy = false;
  final Set<int> _selected = {};
  Map<String, int> _counts = {};
  int _countRun = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({
    bool more = false,
    bool silent = false,
    bool refresh = false,
  }) async {
    if (refresh) ref.read(resourceRepositoryProvider).clearCache();
    setState(() {
      if (more) {
        _loadingMore = true;
      } else if (!silent) {
        _loading = true;
        _error = null;
      }
    });
    final page = more ? _page + 1 : 1;
    try {
      final result = await ref.read(resourceRepositoryProvider).list(
            widget.module.path,
            query: {
              if (_query.isNotEmpty) 'q': _query,
              if (_from != null && _to != null) ...{
                'from': isoDate(_from!),
                'to': isoDate(_to!),
              },
              ..._choices,
            },
            page: page,
          );
      if (!mounted) return;
      if (!more) _loadCounts(result.total);
      setState(() {
        if (!more) _items.clear();
        _items.addAll(result.items);
        _page = result.currentPage;
        _hasMore = result.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  /// Fills the badge on every filter chip: how many records it would show,
  /// given the other filters in use. Failures only leave the badge out.
  Future<void> _loadCounts(int? currentTotal) async {
    final module = widget.module;
    if (!module.dateFilter && module.quickFilters.isEmpty) return;
    final run = ++_countRun;
    final repo = ref.read(resourceRepositoryProvider);

    Map<String, dynamic> query({
      DateSpan? span,
      bool dates = true,
      Map<String, String>? choices,
    }) {
      final useFrom = span?.from ?? (dates ? _from : null);
      final useTo = span?.to ?? (dates ? _to : null);
      return {
        if (_query.isNotEmpty) 'q': _query,
        if (useFrom != null && useTo != null) ...{
          'from': isoDate(useFrom),
          'to': isoDate(useTo),
        },
        ...(choices ?? _choices),
        'per_page': 1,
      };
    }

    final wanted = <String, Map<String, dynamic>>{
      'all': query(dates: false, choices: const {}),
      if (module.dateFilter) ...{
        'today': query(span: DateRanges.today()),
        'this_week': query(span: DateRanges.thisWeek()),
        'this_month': query(span: DateRanges.thisMonth()),
      },
      for (final filter in module.quickFilters)
        for (final value in filter.options.keys)
          '${filter.param}-$value': query(
            choices: {..._choices, filter.param: value},
          ),
    };

    final counts = <String, int>{};
    await Future.wait([
      for (final entry in wanted.entries)
        () async {
          try {
            final page = await repo.list(module.path, query: entry.value);
            if (page.total != null) counts[entry.key] = page.total!;
          } on ApiException {
            // No badge for this chip.
          }
        }(),
    ]);

    if (!mounted || run != _countRun) return;
    if (_from != null && _to != null && currentTotal != null) {
      counts['pick'] = currentTotal;
    }
    setState(() => _counts = counts);
  }

  /// Suit labels can be printed when the business uses barcode labels.
  bool _canPrint(AuthUser? user) =>
      user != null &&
      widget.module.id == 'stock_items' &&
      user.canAny(const ['inventory.view']) &&
      user.featureEnabled('barcode_labels');

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  Future<void> _selectAll() async {
    setState(() => _busy = true);
    try {
      // Pull in every page first so "all" really means all of them.
      while (_hasMore && _items.length < 2000 && mounted) {
        await _load(more: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _selected.addAll(_items.map((item) => item['id']).whereType<int>());
          _busy = false;
        });
      }
    }
  }

  Future<void> _print() async {
    if (_selected.isEmpty) return;
    setState(() => _busy = true);
    try {
      await printLabels(ref, _selected);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _stopSelecting() => setState(() {
        _selecting = false;
        _selected.clear();
      });

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final user = ref.watch(authControllerProvider).value;
    final module = widget.module;
    final colors = context.domainColors;

    return Scaffold(
      appBar: BrandedAppBar(
        leading: _selecting
            ? IconButton(
                key: const Key('select-close'),
                icon: const Icon(Icons.close),
                onPressed: _stopSelecting,
              )
            : null,
        title: _selecting
            ? '${_selected.length} ${strings.word('selected')}'
            : strings.moduleTitle(module.id),
        actions: [
          if (_selecting) ...[
            IconButton(
              key: const Key('select-all'),
              tooltip: strings.word('select_all'),
              icon: const Icon(Icons.select_all),
              onPressed: _busy ? null : _selectAll,
            ),
            IconButton(
              key: const Key('print-labels'),
              tooltip: strings.word('print_labels'),
              icon: const Icon(Icons.print_outlined),
              onPressed: _busy || _selected.isEmpty ? null : _print,
            ),
          ] else ...[
            if (_canPrint(user))
              IconButton(
                key: const Key('select-start'),
                tooltip: strings.word('print_labels'),
                icon: const Icon(Icons.qr_code_2),
                onPressed: () => setState(() => _selecting = true),
              ),
            RefreshButton(
              tooltip: strings.word('refresh'),
              onPressed: () => _load(refresh: true),
            ),
          ],
        ],
      ),
      floatingActionButton: !_selecting && user != null && module.mayCreate(user)
          ? FloatingActionButton.extended(
              key: const Key('module-add'),
              icon: const Icon(Icons.add),
              label: Text(strings.word('add')),
              onPressed: () => _open(
                ModuleFormScreen(
                  title: strings.moduleTitle(module.id),
                  fields: module.fields,
                  autoUuid: module.autoUuid,
                  offlinePath: module.offline ? module.path : null,
                  submit: (repo, body) =>
                      repo.send('POST', module.path, body).then((_) {}),
                  submitAndPrint: module.id == 'sales' &&
                          user.featureEnabled('sale_receipts')
                      ? (repo, body) async {
                          final sale =
                              await repo.send('POST', module.path, body);
                          // The sale is saved; a printing problem must not
                          // make the person save it a second time.
                          try {
                            await printSaleReceipt(ref, sale, ReceiptLayout.roll);
                          } on Object {
                            // Receipt can be printed again from the sale.
                          }
                        }
                      : null,
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: Column(
              children: [
                if (module.searchable)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: TextField(
                      key: const Key('module-search'),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: strings.word('search'),
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onSubmitted: (text) {
                        _query = text.trim();
                        _load();
                      },
                    ),
                  ),
                if (module.dateFilter || module.quickFilters.isNotEmpty)
                  FilterBar(
                    word: strings.word,
                    showDates: module.dateFilter,
                    from: _from,
                    to: _to,
                    onDates: (from, to) {
                      _from = from;
                      _to = to;
                      _load();
                    },
                    groups: [
                      for (final filter in module.quickFilters)
                        FilterGroup(
                          param: filter.param,
                          options: filter.options,
                        ),
                    ],
                    selected: _choices,
                    counts: _counts,
                    onClear: () {
                      _from = null;
                      _to = null;
                      _choices.clear();
                      _load();
                    },
                    onChoice: (param, value) {
                      if (value == null) {
                        _choices.remove(param);
                      } else {
                        _choices[param] = value;
                      }
                      _load();
                    },
                  ),
                Expanded(child: _body(strings, colors)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(AppStrings strings, DomainColors colors) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return PullToRefresh(
        onRefresh: () => _load(silent: true, refresh: true),
        child: ErrorView(
          message: _error!,
          retryLabel: strings.retry,
          onRetry: () => _load(refresh: true),
        ),
      );
    }
    if (_items.isEmpty) {
      return PullToRefresh(
        onRefresh: () => _load(silent: true, refresh: true),
        child: EmptyView(message: strings.word('no_records')),
      );
    }

    final module = widget.module;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true, refresh: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return TextButton(
              key: const Key('module-more'),
              onPressed: _loadingMore ? null : () => _load(more: true),
              child: Text(strings.word('load_more')),
            );
          }
          final item = _items[index];
          final id = item['id'] is int ? item['id'] as int : null;
          final tile = AppListTile(
            key: Key('row-${item['id']}'),
            icon: module.icon,
            color: colors.of(module.area),
            title: module.title(item, strings),
            subtitle: module.subtitle(item, strings),
            onTap: _selecting && id != null
                ? () => _toggle(id)
                : module.hasDetail
                    ? () => _open(ModuleDetailScreen(module: module, item: item))
                    : null,
          );
          if (!_selecting || id == null) return tile;
          return Row(
            children: [
              Checkbox(
                key: Key('check-$id'),
                value: _selected.contains(id),
                onChanged: (_) => _toggle(id),
              ),
              Expanded(child: tile),
            ],
          );
        },
      ),
    );
  }
}
