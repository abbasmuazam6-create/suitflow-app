import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/pdf/pdf_output.dart';
import '../../../core/pdf/report_pdf.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/filter_bar.dart';
import '../../../core/widgets/pull_to_refresh.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/module_strings.dart';
import '../domain/report_model.dart';

/// Loads one report from [path] and shows it as figures and bordered tables,
/// with a date range when the report has one and a PDF for printing.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({
    super.key,
    required this.title,
    required this.path,
    this.dates = false,
  });

  final String title;
  final String path;

  /// The API takes `from` and `to` for this report.
  final bool dates;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  DateTime? _from;
  DateTime? _to;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(resourceRepositoryProvider).get(
            widget.path,
            query: {
              if (_from != null && _to != null) ...{
                'from': isoDate(_from!),
                'to': isoDate(_to!),
              },
            },
          );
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

  String get _period => _from != null && _to != null
      ? '${isoDate(_from!)} to ${isoDate(_to!)}'
      : 'All dates';

  Future<void> _pdf() async {
    final data = _data;
    if (data == null) return;
    const english = AppStrings(Locale('en'));
    final blocks = buildReportBlocks(data);
    final business =
        ref.read(authControllerProvider).value?.businessName ?? '';

    final sections = [
      for (final block in blocks)
        switch (block) {
          FiguresBlock() => PdfSection(
              title: block.titleKey == null ? null : english.field(block.titleKey!),
              rows: [
                for (final row in block.rows)
                  [english.field(row.key), reportCell(english, row.key, row.value)],
              ],
            ),
          TableBlock() => PdfSection(
              title: english.field(block.titleKey!),
              headers: [for (final c in block.columns) english.field(c)],
              rows: [
                for (final row in block.rows)
                  [
                    for (var i = 0; i < block.columns.length; i++)
                      reportCell(english, block.columns[i], row[i]),
                  ],
              ],
              rightAligned: {
                for (var i = 0; i < block.columns.length; i++)
                  if (isNumericColumn(block.rows, i)) i,
              },
            ),
        },
    ];

    final bytes = await buildReportPdf(
      business: business,
      title: widget.title,
      period: _period,
      generatedOn: todayIso(),
      sections: sections,
    );
    await ref.read(pdfOutputProvider).show(bytes, '${widget.title}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            key: const Key('report-pdf'),
            tooltip: strings.word('pdf'),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _data == null ? null : _pdf,
          ),
          RefreshButton(tooltip: strings.word('refresh'), onPressed: _load),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: Column(
              children: [
                if (widget.dates)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: FilterBar(
                      word: strings.word,
                      showDates: true,
                      from: _from,
                      to: _to,
                      onDates: (from, to) {
                        _from = from;
                        _to = to;
                        _load();
                      },
                    ),
                  ),
                Expanded(child: _body(strings)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(AppStrings strings) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return PullToRefresh(
        onRefresh: () => _load(silent: true),
        child: ErrorView(
          message: _error!,
          retryLabel: strings.retry,
          onRetry: _load,
        ),
      );
    }

    final blocks = buildReportBlocks(_data ?? const {});
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (blocks.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(child: Text(strings.word('no_records'))),
            ),
          for (var i = 0; i < blocks.length; i++) ...[
            if (blocks[i].titleKey != null)
              SectionHeader(strings.field(blocks[i].titleKey!)),
            switch (blocks[i]) {
              final FiguresBlock block => _Figures(block: block, strings: strings),
              final TableBlock block => _BorderedTable(
                  key: Key('report-table-$i'),
                  block: block,
                  strings: strings,
                ),
            },
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.block, required this.strings});

  final FiguresBlock block;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        children: [
          for (final row in block.rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.field(row.key),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    reportCell(strings, row.key, row.value),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A table with a line around every cell and a shaded header, like a printed
/// report. Wide tables scroll sideways.
class _BorderedTable extends StatelessWidget {
  const _BorderedTable({super.key, required this.block, required this.strings});

  final TableBlock block;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget cell(String text, {bool header = false, bool number = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          child: Text(
            text,
            textAlign: number ? TextAlign.end : TextAlign.start,
            style: header ? theme.textTheme.labelLarge : theme.textTheme.bodyMedium,
          ),
        );

    final numeric = [
      for (var i = 0; i < block.columns.length; i++)
        isNumericColumn(block.rows, i),
    ];

    return AppCard(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: theme.colorScheme.outlineVariant),
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
              ),
              children: [
                for (var i = 0; i < block.columns.length; i++)
                  cell(strings.field(block.columns[i]), header: true, number: numeric[i]),
              ],
            ),
            for (final row in block.rows)
              TableRow(
                children: [
                  for (var i = 0; i < block.columns.length; i++)
                    cell(
                      reportCell(strings, block.columns[i], row[i]),
                      number: numeric[i],
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
