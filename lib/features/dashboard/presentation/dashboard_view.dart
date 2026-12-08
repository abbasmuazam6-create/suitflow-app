import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/rank_row.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/split_bar.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../../core/widgets/tape_chart.dart';
import '../../modules/domain/module_strings.dart';

Map<String, dynamic>? _map(Object? value) =>
    value is Map<String, dynamic> ? value : null;

List<Map<String, dynamic>> _list(Object? value) => [
      if (value is List)
        for (final row in value)
          if (row is Map<String, dynamic>) row,
    ];

int _int(Object? value) => value is num ? value.toInt() : 0;

/// Everything the dashboard shows, drawn from the `GET dashboard` data. A
/// block that is missing (no permission, option off) is simply left out.
class DashboardView extends StatelessWidget {
  const DashboardView({super.key, required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colors = context.domainColors;
    final theme = Theme.of(context);

    final sales = _map(data['sales']);
    final stock = _map(data['stock']);
    final stockValue = _map(data['stock_value']);
    final receivable = _map(data['receivable']);
    final recoveries = _map(data['recoveries']);
    final expenses = _map(data['expenses']);
    final purchases = _map(data['purchases']);
    final production = _map(data['production']);
    final customers = _map(data['customers']);
    final reps = _map(data['representatives']);

    final tiles = <Widget>[
      if (sales != null)
        StatTile(
          key: const Key('stat-sales-month'),
          icon: Icons.point_of_sale,
          color: colors.trading,
          label: strings.word('sales_month'),
          value: formatAmount(_int(_map(sales['month'])?['total'])),
          caption:
              '${_int(_map(sales['month'])?['count'])} ${strings.word('sales_count')}',
        ),
      if (receivable != null)
        StatTile(
          key: const Key('stat-receivable'),
          icon: Icons.account_balance_wallet_outlined,
          color: colors.stockAndAccounts,
          label: strings.word('receivable'),
          value: formatAmount(_int(receivable['total'])),
          caption:
              '${_int(receivable['customers_owing'])} ${strings.word('customers_owing')}',
        ),
      if (stock != null)
        StatTile(
          key: const Key('stat-warehouse'),
          icon: Icons.warehouse_outlined,
          color: colors.stockAndAccounts,
          label: strings.word('in_warehouse'),
          value: '${_int(stock['in_warehouse'])}',
          caption: stockValue == null
              ? null
              : formatAmount(_int(stockValue['in_warehouse'])),
        ),
      if (stock != null)
        StatTile(
          key: const Key('stat-with-reps'),
          icon: Icons.luggage_outlined,
          color: colors.trading,
          label: strings.word('with_representative'),
          value: '${_int(stock['with_representative'])}',
          caption: stockValue == null
              ? null
              : formatAmount(_int(stockValue['with_representative'])),
        ),
      if (recoveries != null)
        StatTile(
          key: const Key('stat-recoveries'),
          icon: Icons.payments_outlined,
          color: colors.stockAndAccounts,
          label: strings.word('collected_month'),
          value: formatAmount(_int(recoveries['month'])),
        ),
      if (expenses != null)
        StatTile(
          key: const Key('stat-expenses'),
          icon: Icons.receipt_long_outlined,
          color: colors.manufacturing,
          label: strings.word('expenses_month'),
          value: formatAmount(_int(expenses['month'])),
        ),
      if (purchases != null)
        StatTile(
          key: const Key('stat-purchases'),
          icon: Icons.shopping_cart_outlined,
          color: colors.trading,
          label: strings.word('purchases_month'),
          value: formatAmount(_int(purchases['month'])),
          caption:
              '${strings.word('unpaid')} ${formatAmount(_int(purchases['unpaid']))}',
        ),
      if (production != null)
        StatTile(
          key: const Key('stat-production'),
          icon: Icons.precision_manufacturing_outlined,
          color: colors.manufacturing,
          label: strings.word('open_batches'),
          value: '${_int(production['open_batches'])}',
          caption:
              '${_int(production['planned_suits'])} ${strings.word('suits_planned')}',
        ),
      if (customers != null)
        StatTile(
          key: const Key('stat-customers'),
          icon: Icons.people_outline,
          color: colors.trading,
          label: strings.moduleTitle('customers'),
          value: '${_int(customers['total'])}',
          caption: reps == null
              ? null
              : '${_int(reps['active'])} ${strings.word('active_representatives')}',
        ),
    ];

    final topProducts = _list(sales?['top_products']);
    final topDebtors = _list(receivable?['top']);
    final topReps = _list(reps?['top']);
    final recent = _list(sales?['recent']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sales != null) _hero(context, strings, colors, sales),
        if (tiles.isNotEmpty) ...[
          SectionHeader(strings.word('overview')),
          _grid(tiles),
        ],
        if (_map(sales?['payment_split']) case final split?) ...[
          SectionHeader(
            strings.word('cash_vs_credit'),
            trailing: strings.word('month'),
          ),
          AppCard(
            child: SplitBar(
              firstLabel: strings.word('cash'),
              firstValue: _int(split['cash']),
              firstColor: colors.stockAndAccounts,
              secondLabel: strings.word('credit'),
              secondValue: _int(split['credit']),
              secondColor: colors.manufacturing,
              format: (v) => formatAmount(v),
            ),
          ),
        ],
        if (stock != null && stock.isNotEmpty) ...[
          SectionHeader(strings.word('stock_by_status')),
          AppCard(
            child: Column(
              children: [
                for (final entry in stock.entries)
                  RankRow(
                    title: strings.option(entry.key),
                    value: '${_int(entry.value)}',
                    share: _share(
                      _int(entry.value),
                      stock.values.map(_int),
                    ),
                    color: colors.stockAndAccounts,
                  ),
              ],
            ),
          ),
        ],
        if (topProducts.isNotEmpty) ...[
          SectionHeader(
            strings.word('top_products'),
            trailing: strings.word('month'),
          ),
          AppCard(
            child: Column(
              children: [
                for (final row in topProducts)
                  RankRow(
                    title: '${row['name']}',
                    value: '${_int(row['suits'])}',
                    share: _share(
                      _int(row['suits']),
                      topProducts.map((r) => _int(r['suits'])),
                    ),
                    color: colors.trading,
                    caption: formatAmount(_int(row['revenue'])),
                  ),
              ],
            ),
          ),
        ],
        if (topReps.isNotEmpty) ...[
          SectionHeader(
            strings.word('top_representatives'),
            trailing: strings.word('month'),
          ),
          AppCard(
            child: Column(
              children: [
                for (final row in topReps)
                  RankRow(
                    title: '${row['name']}',
                    value: formatAmount(_int(row['total'])),
                    share: _share(
                      _int(row['total']),
                      topReps.map((r) => _int(r['total'])),
                    ),
                    color: colors.trading,
                    caption: '${_int(row['sales'])} ${strings.word('sales_count')}',
                  ),
              ],
            ),
          ),
        ],
        if (topDebtors.isNotEmpty) ...[
          SectionHeader(strings.word('top_debtors')),
          AppCard(
            child: Column(
              children: [
                for (final row in topDebtors)
                  RankRow(
                    title: '${row['name']}',
                    value: formatAmount(_int(row['balance'])),
                    share: _share(
                      _int(row['balance']),
                      topDebtors.map((r) => _int(r['balance'])),
                    ),
                    color: colors.manufacturing,
                  ),
              ],
            ),
          ),
        ],
        if (recent.isNotEmpty) ...[
          SectionHeader(strings.word('recent_sales')),
          AppCard(
            child: Column(
              children: [
                for (final row in recent)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row['customer'] ?? strings.word('walk_in')}',
                                style: theme.textTheme.bodyMedium,
                              ),
                              Text(
                                '${row['sold_on']}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatAmount(_int(row['total'])),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  double _share(int value, Iterable<int> all) {
    final peak = all.fold<int>(0, (m, v) => v > m ? v : m);
    return peak == 0 ? 0 : value / peak;
  }

  Widget _grid(List<Widget> tiles) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: AppSpacing.sm));
    }
    return Column(children: rows);
  }

  Widget _hero(
    BuildContext context,
    AppStrings strings,
    DomainColors colors,
    Map<String, dynamic> sales,
  ) {
    final theme = Theme.of(context);
    final today = _map(sales['today']);
    final week = _list(sales['week']);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.word('sales_today'),
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.onHeaderMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                formatAmount(_int(today?['total'])),
                key: const Key('hero-total'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.onHeader,
                ),
              ),
            ),
            Text(
              '${_int(today?['count'])} ${strings.word('sales_count')}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.onHeaderMuted,
              ),
            ),
            if (week.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              TapeChart(
                values: [for (final day in week) _int(day['total'])],
                labels: [
                  for (final day in week)
                    '${day['date']}'.length >= 10
                        ? '${day['date']}'.substring(8, 10)
                        : '',
                ],
                color: AppColors.amber,
                tickColor: AppColors.onHeaderMuted,
                labelColor: AppColors.onHeaderMuted,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${strings.word('week_total')}  ${formatAmount(week.fold<int>(0, (sum, day) => sum + _int(day['total'])))}',
                key: const Key('hero-week-total'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.onHeaderMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
