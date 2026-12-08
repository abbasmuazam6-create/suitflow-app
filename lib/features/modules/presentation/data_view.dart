import 'package:flutter/material.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../domain/module_strings.dart';

/// Shows any record or report from the API as labelled rows, so new fields
/// appear without a new screen. Whole-number money fields get separators.
class DataView extends StatelessWidget {
  const DataView({super.key, required this.data, this.hiddenKeys = const {'id'}});

  final Object? data;
  final Set<String> hiddenKeys;

  static const _optionKeys = {
    'status',
    'type',
    'kind',
    'payment_type',
    'basis',
  };

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final value = data;

    if (value is Map) {
      final rows = <Widget>[];
      for (final entry in value.entries) {
        final key = '${entry.key}';
        if (hiddenKeys.contains(key) || entry.value == null) continue;
        rows.add(_entry(context, strings, theme, key, entry.value));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows,
      );
    }

    if (value is List) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final item in value) _listItem(context, item)],
      );
    }

    return Text(_scalar(strings, '', value));
  }

  Widget _entry(
    BuildContext context,
    AppStrings strings,
    ThemeData theme,
    String key,
    Object? value,
  ) {
    final label = strings.field(key);

    if (value is Map || (value is List && value.any((e) => e is Map))) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.md),
              child: DataView(data: value, hiddenKeys: hiddenKeys),
            ),
          ],
        ),
      );
    }

    final text = value is List
        ? value.map((e) => _scalar(strings, key, e)).join(', ')
        : _scalar(strings, key, value);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 3,
            child: Text(text, style: theme.textTheme.titleSmall),
          ),
        ],
      ),
    );
  }

  Widget _listItem(BuildContext context, Object? item) {
    if (item is Map) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: DataView(data: item, hiddenKeys: hiddenKeys),
        ),
      );
    }
    return Text(_scalar(AppStrings.of(context), '', item));
  }

  static String format(AppStrings strings, String key, Object? value) =>
      const DataView(data: null)._scalar(strings, key, value);

  String _scalar(AppStrings strings, String key, Object? value) {
    if (value is bool) return strings.word(value ? 'yes' : 'no');
    if (value is int && looksLikeMoney(key)) return formatAmount(value);
    if (value is String && _optionKeys.contains(key)) {
      return strings.option(value);
    }
    return '$value';
  }
}
