import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/pdf/ledger_pdf.dart';
import '../../../core/pdf/pdf_output.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/pull_to_refresh.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import '../../business/data/pdf_brand_loader.dart';
import '../../business/presentation/business_logo.dart';

/// A customer's or supplier's account: the balance up top, then every entry
/// with the running balance, and a PDF statement to print or share.
class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({
    super.key,
    required this.title,
    required this.path,
    required this.kind,
  });

  final String title;
  final String path;
  final LedgerKind kind;

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false, bool refresh = false}) async {
    if (refresh) ref.read(resourceRepositoryProvider).clearCache();
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(resourceRepositoryProvider).get(widget.path);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  String _name() {
    final owner = _data?['customer'] ?? _data?['supplier'];
    return owner is Map ? '${owner['name'] ?? widget.title}' : widget.title;
  }

  String _balanceCaption(AppStrings strings, int balance) {
    if (balance == 0) return strings.word('settled');
    final customer = widget.kind == LedgerKind.customer;
    final positive = balance > 0;
    return strings.word(customer == positive ? 'owes_you' : 'you_owe');
  }

  Future<void> _pdf() async {
    final data = _data;
    if (data == null) return;
    final balance = (data['balance'] as num?)?.toInt() ?? 0;
    final bytes = await buildLedgerPdf(
      title: '${widget.title} - ${_name()}',
      subtitle: isoDate(DateTime.now()),
      data: data,
      balanceLabel: _balanceCaption(const AppStrings(Locale('en')), balance),
      brand: await loadPdfBrand(ref),
    );
    await ref.read(pdfOutputProvider).show(bytes, 'ledger-${_name()}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return Scaffold(
      appBar: BrandedAppBar(
        title: widget.title,
        actions: [
          IconButton(
            key: const Key('ledger-pdf'),
            tooltip: strings.word('pdf'),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _data == null ? null : _pdf,
          ),
          RefreshButton(tooltip: strings.word('refresh'), onPressed: () => _load(refresh: true)),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? PullToRefresh(
                        onRefresh: () => _load(silent: true, refresh: true),
                        child: ErrorView(
                          message: _error!,
                          retryLabel: strings.retry,
                          onRetry: () => _load(refresh: true),
                        ),
                      )
                    : _content(strings),
          ),
        ),
      ),
    );
  }

  Widget _content(AppStrings strings) {
    final theme = Theme.of(context);
    final colors = context.domainColors;
    final data = _data ?? const <String, dynamic>{};
    final balance = (data['balance'] as num?)?.toInt() ?? 0;
    final entries = [
      for (final entry in (data['entries'] as List? ?? const []))
        if (entry is Map<String, dynamic>) entry,
    ];
    final charged = entries.fold<int>(0, (s, e) => s + ((e['debit'] as num?)?.toInt() ?? 0));
    final received = entries.fold<int>(0, (s, e) => s + ((e['credit'] as num?)?.toInt() ?? 0));
    final owed = balance > 0;

    return RefreshIndicator(
      onRefresh: () => _load(silent: true, refresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name(), style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  formatAmount(balance),
                  key: const Key('ledger-balance'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: balance == 0
                        ? theme.colorScheme.onSurface
                        : (owed ? colors.trading : colors.stockAndAccounts),
                  ),
                ),
                Text(
                  _balanceCaption(strings, balance),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _Figure(strings.word('ledger_debit'), charged),
                    _Figure(strings.word('ledger_credit'), received),
                    if (data['opening_balance'] is num)
                      _Figure(
                        strings.word('opening_balance'),
                        (data['opening_balance'] as num).toInt(),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(child: Text(strings.word('no_records'))),
            ),
          for (final entry in entries) _EntryRow(entry: entry, strings: strings),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          Text(formatAmount(value), style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.strings});

  final Map<String, dynamic> entry;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final debit = (entry['debit'] as num?)?.toInt() ?? 0;
    final credit = (entry['credit'] as num?)?.toInt() ?? 0;
    final amount = debit - credit;
    final detail = '${entry['note'] ?? entry['reference'] ?? ''}';
    final type = '${entry['type'] ?? ''}';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.word('ledger_$type'),
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    detail.isEmpty ? '${entry['date'] ?? ''}' : '${entry['date']} · $detail',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${amount > 0 ? '+' : ''}${formatAmount(amount)}',
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  formatAmount((entry['balance'] as num?) ?? 0),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
