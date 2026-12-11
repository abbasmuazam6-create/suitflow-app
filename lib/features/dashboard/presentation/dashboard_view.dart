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
import '../../modules/domain/module_strings.dart';

Map<String, dynamic>? _map(Object? value) =>
    value is Map<String, dynamic> ? value : null;

List<Map<String, dynamic>> _list(Object? value) => [
      if (value is List)
        for (final row in value)
          if (row is Map<String, dynamic>) row,
    ];

int _int(Object? value) => value is num ? value.toInt() : 0;

/// An amount of money with its currency, e.g. "PKR 1,250,000".
String _money(AppStrings strings, num value) =>
    '${strings.word('currency')} ${formatAmount(value)}';

/// Which part of the dashboard a [DashboardView] draws.
enum DashboardPart { all, summary, details }

/// Everything the dashboard shows, drawn from the `GET dashboard` data. A
/// block that is missing (no permission, option off) is simply left out.
class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    required this.data,
    this.part = DashboardPart.all,
  });

  final Map<String, dynamic> data;

  /// Home shows the summary first, then the modules, then the details.
  final DashboardPart part;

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
          value: _money(strings, _int(_map(sales['month'])?['total'])),
          caption:
              '${_int(_map(sales['month'])?['count'])} ${strings.word('sales_count')}',
        ),
      if (receivable != null)
        StatTile(
          key: const Key('stat-receivable'),
          icon: Icons.account_balance_wallet_outlined,
          color: colors.stockAndAccounts,
          label: strings.word('receivable'),
          value: _money(strings, _int(receivable['total'])),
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
              : _money(strings, _int(stockValue['in_warehouse'])),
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
              : _money(strings, _int(stockValue['with_representative'])),
        ),
      if (recoveries != null)
        StatTile(
          key: const Key('stat-recoveries'),
          icon: Icons.payments_outlined,
          color: colors.stockAndAccounts,
          label: strings.word('collected_month'),
          value: _money(strings, _int(recoveries['month'])),
        ),
      if (expenses != null)
        StatTile(
          key: const Key('stat-expenses'),
          icon: Icons.receipt_long_outlined,
          color: colors.manufacturing,
          label: strings.word('expenses_month'),
          value: _money(strings, _int(expenses['month'])),
        ),
      if (purchases != null)
        StatTile(
          key: const Key('stat-purchases'),
          icon: Icons.shopping_cart_outlined,
          color: colors.trading,
          label: strings.word('purchases_month'),
          value: _money(strings, _int(purchases['month'])),
          caption:
              '${strings.word('unpaid')} ${_money(strings, _int(purchases['unpaid']))}',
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

    final summary = part != DashboardPart.details;
    final details = part != DashboardPart.summary;
    final split = _map(sales?['payment_split']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (summary && sales != null) _hero(context, strings, colors, sales),
        if (summary && stock != null) ...[
          const SizedBox(height: AppSpacing.md),
          _suitsCard(context, strings, colors, stock, stockValue, production),
        ],
        if (details && tiles.isNotEmpty) ...[
          SectionHeader(strings.word('overview')),
          _grid(tiles),
        ],
        if (details && split != null) ...[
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
              format: (v) => _money(strings, v),
            ),
          ),
        ],
        if (details && stock != null && stock.isNotEmpty) ...[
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
        if (details && topProducts.isNotEmpty) ...[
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
                    caption: _money(strings, _int(row['revenue'])),
                  ),
              ],
            ),
          ),
        ],
        if (details && topReps.isNotEmpty) ...[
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
                    value: _money(strings, _int(row['total'])),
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
        if (details && topDebtors.isNotEmpty) ...[
          SectionHeader(strings.word('top_debtors')),
          AppCard(
            child: Column(
              children: [
                for (final row in topDebtors)
                  RankRow(
                    title: '${row['name']}',
                    value: _money(strings, _int(row['balance'])),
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
        if (details && recent.isNotEmpty) ...[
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
                          _money(strings, _int(row['total'])),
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

  /// The suits at a glance: how many finished suits are ready to sell, where
  /// they are and what they are worth.
  Widget _suitsCard(
    BuildContext context,
    AppStrings strings,
    DomainColors colors,
    Map<String, dynamic> stock,
    Map<String, dynamic>? value,
    Map<String, dynamic>? production,
  ) {
    final theme = Theme.of(context);
    final inWarehouse = _int(stock['in_warehouse']);
    final withReps = _int(stock['with_representative']);
    final ready = inWarehouse + withReps;
    final readyValue = value == null
        ? null
        : _int(value['in_warehouse']) + _int(value['with_representative']);

    Widget figure(String key, String label, String count, String? caption,
        Color color) {
      return Expanded(
        child: Column(
          key: Key(key),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              count,
              style: theme.textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (caption != null)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(caption, style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      );
    }

    return AppCard(
      key: const Key('suits-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checkroom_outlined, color: colors.stockAndAccounts),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  strings.word('finished_suits'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '$ready ${strings.word('ready_to_sell')}',
            key: const Key('suits-ready'),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (readyValue != null)
            Text(
              _money(strings, readyValue),
              key: const Key('suits-ready-value'),
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.stockAndAccounts,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              figure(
                'suits-warehouse',
                strings.word('in_warehouse'),
                '$inWarehouse',
                value == null ? null : _money(strings, _int(value['in_warehouse'])),
                colors.stockAndAccounts,
              ),
              figure(
                'suits-reps',
                strings.word('with_representative'),
                '$withReps',
                value == null
                    ? null
                    : _money(strings, _int(value['with_representative'])),
                colors.trading,
              ),
              figure(
                'suits-sold',
                strings.word('sold'),
                '${_int(stock['sold'])}',
                null,
                colors.manufacturing,
              ),
            ],
          ),
          if (production != null) ...[
            const Divider(height: AppSpacing.lg),
            Row(
              key: const Key('suits-made'),
              children: [
                Icon(Icons.precision_manufacturing_outlined,
                    color: colors.manufacturing),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${_int(production['finished_month'])} ${strings.word('made_this_month')}  |  ${_int(production['finished_total'])} ${strings.word('made_total')}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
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

  /// A small label and amount inside the hero card.
  Widget _heroFigure(BuildContext context, String label, String value, Key key) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: AppColors.onHeaderMuted,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                color: AppColors.onHeader,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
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
                _money(strings, _int(today?['total'])),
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
              Row(
                children: [
                  _heroFigure(
                    context,
                    strings.word('yesterday'),
                    week.length >= 2
                        ? _money(strings, _int(week[week.length - 2]['total']))
                        : '-',
                    const Key('hero-yesterday'),
                  ),
                  _heroFigure(
                    context,
                    strings.word('week_total'),
                    _money(
                      strings,
                      week.fold<int>(0, (sum, day) => sum + _int(day['total'])),
                    ),
                    const Key('hero-week-total'),
                  ),
                  _heroFigure(
                    context,
                    strings.word('month'),
                    _money(strings, _int(_map(sales['month'])?['total'])),
                    const Key('hero-month'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
