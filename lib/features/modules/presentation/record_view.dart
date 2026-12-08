import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import 'data_view.dart';

/// One record laid out for reading: a header with its status, the main
/// amounts as figure cards, the plain facts in one card, then related records
/// (the items of a sale, the customer) as small cards. It reads any record, so
/// new API fields appear without a new screen.
class RecordView extends StatelessWidget {
  const RecordView({
    super.key,
    required this.module,
    required this.item,
    this.actions = const [],
  });

  final ModuleConfig module;
  final Map<String, dynamic> item;

  /// Buttons shown right under the header.
  final List<Widget> actions;

  static const _statusKeys = ['status', 'payment_type', 'type', 'kind', 'basis'];
  static const _figureKeys = ['total', 'paid', 'due', 'amount', 'balance'];
  static const _hiddenKeys = {'id', 'client_uuid', 'created_by', 'business_id'};
  static const _titleKeys = ['product', 'name', 'title', 'barcode', 'description'];

  bool _hidden(String key) {
    if (_hiddenKeys.contains(key)) return true;
    // "customer_id" is noise when the customer itself is part of the record.
    return key.endsWith('_id') && item[key.substring(0, key.length - 3)] is Map;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.domainColors;
    final accent = colors.of(module.area);

    final shown = <String>{};
    final statuses = [
      for (final key in _statusKeys)
        if (item[key] is String && (item[key] as String).isNotEmpty) key,
    ];
    shown.addAll(statuses);

    var figureKeys = [
      for (final key in _figureKeys)
        if (item[key] is num) key,
    ];
    if (figureKeys.isEmpty) {
      figureKeys = [
        for (final entry in item.entries)
          if (entry.value is num && looksLikeMoney(entry.key) && !_hidden(entry.key))
            entry.key,
      ];
    }
    figureKeys = figureKeys.take(3).toList();
    shown.addAll(figureKeys);

    final facts = <MapEntry<String, Object?>>[];
    final related = <MapEntry<String, Object?>>[];
    for (final entry in item.entries) {
      final key = entry.key;
      final value = entry.value;
      if (value == null || shown.contains(key) || _hidden(key)) continue;
      if (value is Map || (value is List && value.any((e) => e is Map))) {
        related.add(entry);
      } else {
        facts.add(entry);
      }
    }

    Color figureColor(String key, num value) {
      if (key == 'due' || key == 'balance') {
        return value > 0 ? scheme.error : colors.stockAndAccounts;
      }
      if (key == 'paid') return colors.stockAndAccounts;
      return scheme.primary;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: AppSizes.iconBadge,
                    height: AppSizes.iconBadge,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Icon(module.icon, color: accent),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          module.title(item, strings),
                          style: theme.textTheme.titleLarge,
                        ),
                        Text(
                          module.subtitle(item, strings),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (statuses.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final key in statuses)
                      Chip(
                        key: Key('status-$key'),
                        visualDensity: VisualDensity.compact,
                        label: Text(strings.option('${item[key]}')),
                        backgroundColor: accent.withValues(alpha: 0.12),
                        side: BorderSide.none,
                      ),
                  ],
                ),
              ],
              if (actions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
        if (figureKeys.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < figureKeys.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _Figure(
                    key: Key('figure-${figureKeys[i]}'),
                    label: strings.field(figureKeys[i]),
                    value: formatAmount(item[figureKeys[i]] as num),
                    color: figureColor(figureKeys[i], item[figureKeys[i]] as num),
                  ),
                ),
              ],
            ],
          ),
        ],
        if (facts.isNotEmpty) ...[
          SectionHeader(strings.word('details')),
          AppCard(
            child: Column(
              children: [
                for (var i = 0; i < facts.length; i++) ...[
                  if (i > 0)
                    Divider(height: AppSpacing.md, color: scheme.outlineVariant),
                  _FactRow(
                    label: strings.field(facts[i].key),
                    value: facts[i].value is List
                        ? (facts[i].value as List)
                            .map((e) => DataView.format(strings, facts[i].key, e))
                            .join(', ')
                        : DataView.format(strings, facts[i].key, facts[i].value),
                  ),
                ],
              ],
            ),
          ),
        ],
        for (final entry in related) ...[
          SectionHeader(strings.field(entry.key)),
          if (entry.value is Map)
            AppCard(
              child: Column(
                children: [
                  for (final row in _scalars(entry.value as Map))
                    _FactRow(
                      label: strings.field(row.key),
                      value: DataView.format(strings, row.key, row.value),
                    ),
                ],
              ),
            )
          else
            for (final row in (entry.value as List).whereType<Map>()) ...[
              _ItemTile(
                row: row,
                strings: strings,
                accent: accent,
                titleKeys: _titleKeys,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
        ],
      ],
    );
  }

  List<MapEntry<String, Object?>> _scalars(Map map) => [
        for (final entry in map.entries)
          if (entry.value != null &&
              entry.value is! Map &&
              entry.value is! List &&
              !_hiddenKeys.contains('${entry.key}'))
            MapEntry('${entry.key}', entry.value),
      ];
}

class _Figure extends StatelessWidget {
  const _Figure({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSizes.stripeWidth * 4,
            height: AppSizes.stripeWidth,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: theme.textTheme.titleLarge),
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// A related record (a suit on a sale, a line of an order) as a small card:
/// its name, the other facts underneath and its amount on the right.
class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.row,
    required this.strings,
    required this.accent,
    required this.titleKeys,
  });

  final Map row;
  final AppStrings strings;
  final Color accent;
  final List<String> titleKeys;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    String? titleKey;
    for (final key in titleKeys) {
      if (row[key] is String && (row[key] as String).isNotEmpty) {
        titleKey = key;
        break;
      }
    }
    String? amountKey;
    for (final entry in row.entries) {
      if (entry.value is num && looksLikeMoney('${entry.key}')) {
        amountKey = '${entry.key}';
        break;
      }
    }

    final facts = <String>[
      for (final entry in row.entries)
        if ('${entry.key}' != 'id' &&
            '${entry.key}' != titleKey &&
            '${entry.key}' != amountKey &&
            !'${entry.key}'.endsWith('_id') &&
            entry.value != null &&
            entry.value is! Map &&
            entry.value is! List &&
            entry.value != false)
          entry.value == true
              ? strings.field('${entry.key}')
              : '${strings.field('${entry.key}')}: ${DataView.format(strings, '${entry.key}', entry.value)}',
    ];

    return AppCard(
      child: Row(
        children: [
          Container(
            width: AppSizes.stripeWidth,
            height: AppSizes.iconBadge,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (titleKey != null)
                  Text('${row[titleKey]}', style: theme.textTheme.titleSmall),
                if (facts.isNotEmpty)
                  Text(
                    facts.join('  \u00b7  '),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
              ],
            ),
          ),
          if (amountKey != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              formatAmount(row[amountKey] as num),
              style: theme.textTheme.titleSmall,
            ),
          ],
        ],
      ),
    );
  }
}
