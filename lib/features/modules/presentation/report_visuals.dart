import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/rank_row.dart';
import '../../../core/widgets/split_bar.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/tape_chart.dart';
import '../domain/module_strings.dart';
import '../domain/report_model.dart';

/// A report block drawn for the screen: figures as cards, tables as a chart
/// plus one card per row. Tables themselves are kept for the PDF.
class ReportBlockView extends StatelessWidget {
  const ReportBlockView({super.key, required this.block, required this.strings});

  final ReportBlock block;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => switch (block) {
        final FiguresBlock figures => _FiguresView(block: figures, strings: strings),
        final TableBlock table => _TableView(block: table, strings: strings),
      };
}

IconData _iconFor(String key, Object? value) {
  if (value is int && looksLikeMoney(key)) return Icons.payments_outlined;
  if (key.contains('count') ||
      key == 'sales' ||
      key == 'suits' ||
      key == 'items') {
    return Icons.tag;
  }
  return Icons.analytics_outlined;
}

class _FiguresView extends StatelessWidget {
  const _FiguresView({required this.block, required this.strings});

  final FiguresBlock block;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.domainColors;
    final palette = [
      scheme.primary,
      colors.trading,
      colors.stockAndAccounts,
      colors.manufacturing,
    ];

    final tiles = [
      for (var i = 0; i < block.rows.length; i++)
        StatTile(
          key: Key('report-figure-${block.rows[i].key}'),
          icon: _iconFor(block.rows[i].key, block.rows[i].value),
          color: palette[i % palette.length],
          label: strings.field(block.rows[i].key),
          value: reportCell(strings, block.rows[i].key, block.rows[i].value),
        ),
    ];

    num? figure(String key) {
      for (final row in block.rows) {
        if (row.key == key && row.value is num) return row.value as num;
      }
      return null;
    }

    final total = figure('total');
    final paid = figure('paid');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: i + 1 < tiles.length
                      ? tiles[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
        if (total != null && paid != null && total > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: SplitBar(
              key: const Key('report-split'),
              firstLabel: strings.field('paid'),
              firstValue: paid.toInt(),
              firstColor: colors.stockAndAccounts,
              secondLabel: strings.field('due'),
              secondValue: (total - paid).clamp(0, total).toInt(),
              secondColor: scheme.error,
              format: formatAmount,
            ),
          ),
        ],
      ],
    );
  }
}

class _TableView extends StatelessWidget {
  const _TableView({required this.block, required this.strings});

  final TableBlock block;
  final AppStrings strings;

  static const _preferred = [
    'amount',
    'total',
    'balance',
    'value',
    'collected',
    'items',
    'suits',
  ];
  static const _shownRows = 30;
  static const _chartDays = 14;
  static final _isoDate = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.domainColors;
    final cols = block.columns;
    final rows = block.rows;

    final numeric = [
      for (var i = 0; i < cols.length; i++) isNumericColumn(rows, i),
    ];
    var label = -1;
    for (var i = 0; i < cols.length; i++) {
      final values = rows.map((r) => r[i]).whereType<Object>();
      if (values.isNotEmpty && values.every((v) => v is String)) {
        label = i;
        break;
      }
    }
    int? pick;
    for (final name in _preferred) {
      final index = cols.indexOf(name);
      if (index >= 0 && numeric[index]) {
        pick = index;
        break;
      }
    }
    pick ??= numeric.contains(true) ? numeric.indexOf(true) : null;
    final int? primary = pick;

    String title(List<Object?> row, int n) {
      if (label >= 0 && row[label] != null && '${row[label]}'.isNotEmpty) {
        return reportCell(strings, cols[label], row[label]);
      }
      return '#${n + 1}';
    }

    double valueOf(List<Object?> row) => ((row[primary!] as num?) ?? 0).toDouble();

    Widget? chart;
    if (primary != null && rows.length >= 2) {
      final isDays = label >= 0 &&
          rows.every((r) => _isoDate.hasMatch('${r[label] ?? ''}'));
      if (isDays) {
        final recent = rows.length > _chartDays
            ? rows.sublist(rows.length - _chartDays)
            : rows;
        chart = TapeChart(
          key: const Key('report-tape'),
          values: [for (final r in recent) valueOf(r).round().clamp(0, 1 << 52).toInt()],
          labels: [for (final r in recent) '${r[label]}'.substring(8)],
          color: scheme.primary,
        );
      } else {
        final ranked = [...rows]
          ..sort((a, b) => valueOf(b).abs().compareTo(valueOf(a).abs()));
        final top = ranked.take(8).toList();
        final peak = valueOf(top.first).abs();
        chart = Column(
          key: const Key('report-ranks'),
          children: [
            for (var i = 0; i < top.length; i++)
              RankRow(
                title: title(top[i], i),
                value: reportCell(strings, cols[primary], top[i][primary]),
                share: peak == 0 ? 0 : valueOf(top[i]).abs() / peak,
                color: i.isEven ? scheme.primary : colors.stockAndAccounts,
              ),
          ],
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chart != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.field(cols[primary!]),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                chart,
              ],
            ),
          ),
        for (var n = 0; n < rows.length && n < _shownRows; n++) ...[
          const SizedBox(height: AppSpacing.sm),
          _RowCard(
            title: title(rows[n], n),
            trailing: primary == null
                ? null
                : reportCell(strings, cols[primary], rows[n][primary]),
            facts: [
              for (var i = 0; i < cols.length; i++)
                if (i != label &&
                    i != primary &&
                    rows[n][i] != null &&
                    '${rows[n][i]}'.isNotEmpty)
                  '${strings.field(cols[i])}: ${reportCell(strings, cols[i], rows[n][i])}',
            ],
          ),
        ],
        if (rows.length > _shownRows)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              '+${rows.length - _shownRows} ${strings.word('more_in_pdf')}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// One row of a report as a card: its name, its main figure and the rest as
/// small facts underneath.
class _RowCard extends StatelessWidget {
  const _RowCard({required this.title, required this.facts, this.trailing});

  final String title;
  final String? trailing;
  final List<String> facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: theme.textTheme.titleSmall),
              ),
              if (trailing != null)
                Text(trailing!, style: theme.textTheme.titleMedium),
            ],
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              facts.join('  \u00b7  '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
