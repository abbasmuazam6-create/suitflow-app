import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';
import '../utils/date_ranges.dart';
import '../utils/format.dart';

/// One set of mutually exclusive quick choices, e.g. cash or credit.
class FilterGroup {
  const FilterGroup({required this.param, required this.options});

  final String param;

  /// Value sent to the API mapped to the word shown on the chip.
  final Map<String, String> options;
}

/// A row of quick filters: a date range (ready-made or picked) and choices.
/// It holds no state; the screen keeps the values and reloads.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.word,
    this.showDates = false,
    this.from,
    this.to,
    this.onDates,
    this.groups = const [],
    this.selected = const {},
    this.onChoice,
    this.onClear,
    this.counts = const {},
  });

  /// Turns a word key into the text in the current language.
  final String Function(String key) word;
  final bool showDates;
  final DateTime? from;
  final DateTime? to;
  final void Function(DateTime? from, DateTime? to)? onDates;
  final List<FilterGroup> groups;
  final Map<String, String> selected;
  final void Function(String param, String? value)? onChoice;

  /// Clears everything at once (the All chip). Without it, the dates and each
  /// choice are cleared one by one.
  final VoidCallback? onClear;

  /// How many records each chip would show, by chip id (`all`, `today`,
  /// `this_week`, `this_month`, `pick`, `<param>-<value>`). A chip without an
  /// entry shows no badge.
  final Map<String, int> counts;

  bool get _hasDates => from != null && to != null;
  bool get _any => _hasDates || selected.isNotEmpty;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _hasDates ? DateTimeRange(start: from!, end: to!) : null,
    );
    if (range != null) onDates?.call(range.start, range.end);
  }

  @override
  Widget build(BuildContext context) {
    final span = _hasDates ? DateSpan(from!, to!) : null;

    final presets = <(String, DateSpan)>[
      ('today', DateRanges.today()),
      ('this_week', DateRanges.thisWeek()),
      ('this_month', DateRanges.thisMonth()),
    ];
    final onPreset = span != null && presets.any((p) => p.$2 == span);

    Widget chip({
      Key? key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
      IconData? icon,
      int? count,
    }) =>
        Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
          child: ChoiceChip(
            key: key,
            avatar: icon == null ? null : Icon(icon, size: AppSizes.statIcon),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label),
                if (count != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _CountBadge(
                    key: Key('${(key as ValueKey<String>).value}-count'),
                    count: count,
                    selected: selected,
                  ),
                ],
              ],
            ),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => onTap(),
          ),
        );

    return SizedBox(
      height: AppSizes.filterBarHeight,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
          chip(
            key: const Key('filter-all'),
            label: word('filter_all'),
            count: counts['all'],
            selected: !_any,
            onTap: () {
              if (onClear != null) {
                onClear!();
                return;
              }
              onDates?.call(null, null);
              for (final param in selected.keys.toList()) {
                onChoice?.call(param, null);
              }
            },
          ),
          if (showDates) ...[
            for (final (id, range) in presets)
              chip(
                key: Key('filter-$id'),
                label: word(id),
                count: counts[id],
                selected: span == range,
                onTap: () => onDates?.call(range.from, range.to),
              ),
            chip(
              key: const Key('filter-pick'),
              icon: Icons.date_range,
              count: _hasDates && !onPreset ? counts['pick'] : null,
              label: _hasDates && !onPreset
                  ? '${isoDate(from!)} - ${isoDate(to!)}'
                  : word('pick_dates'),
              selected: _hasDates && !onPreset,
              onTap: () => _pick(context),
            ),
          ],
          for (final group in groups)
            for (final entry in group.options.entries)
              chip(
                key: Key('filter-${group.param}-${entry.key}'),
                label: word(entry.value),
                count: counts['${group.param}-${entry.key}'],
                selected: selected[group.param] == entry.key,
                onTap: () => onChoice?.call(
                  group.param,
                  selected[group.param] == entry.key ? null : entry.key,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The small number on a chip: how many records it would show.
class _CountBadge extends StatelessWidget {
  const _CountBadge({super.key, required this.count, required this.selected});

  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs / 2,
      ),
      decoration: BoxDecoration(
        color: selected ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        formatAmount(count),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
