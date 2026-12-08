import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import 'module_strings.dart';

/// A report from the API, split into the blocks a reader expects: figures and
/// tables. Built from any JSON, so a new field shows up without a new screen.
sealed class ReportBlock {
  const ReportBlock(this.titleKey);

  /// API key of the heading, or null for the first block of loose figures.
  final String? titleKey;
}

class FiguresBlock extends ReportBlock {
  const FiguresBlock(super.titleKey, this.rows);

  final List<MapEntry<String, Object?>> rows;
}

class TableBlock extends ReportBlock {
  const TableBlock(super.titleKey, this.columns, this.rows);

  final List<String> columns;
  final List<List<Object?>> rows;
}

const _hiddenKeys = {'id', 'from', 'to'};

bool _hidden(String key) => _hiddenKeys.contains(key) || key.endsWith('_id');

bool _scalar(Object? value) => value is num || value is String || value is bool;

List<ReportBlock> buildReportBlocks(Map<String, dynamic> data) {
  final loose = <MapEntry<String, Object?>>[];
  final blocks = <ReportBlock>[];

  void walk(String? title, Map<String, dynamic> map, {required bool root}) {
    final figures = <MapEntry<String, Object?>>[];
    final nested = <MapEntry<String, Object?>>[];
    for (final entry in map.entries) {
      if (_hidden(entry.key) || entry.value == null) continue;
      if (_scalar(entry.value)) {
        figures.add(MapEntry(entry.key, entry.value));
      } else {
        nested.add(MapEntry(entry.key, entry.value));
      }
    }
    if (figures.isNotEmpty) {
      if (root) {
        loose.addAll(figures);
      } else {
        blocks.add(FiguresBlock(title, figures));
      }
    }
    for (final entry in nested) {
      final value = entry.value;
      if (value is Map<String, dynamic>) {
        walk(entry.key, value, root: false);
      } else if (value is List) {
        final rows = [for (final row in value) if (row is Map<String, dynamic>) row];
        if (rows.isNotEmpty) {
          final columns = <String>[];
          for (final row in rows) {
            for (final key in row.keys) {
              if (!_hidden(key) && !columns.contains(key)) columns.add(key);
            }
          }
          blocks.add(
            TableBlock(entry.key, columns, [
              for (final row in rows) [for (final c in columns) row[c]],
            ]),
          );
        } else if (value.isNotEmpty) {
          blocks.add(
            FiguresBlock(entry.key, [MapEntry(entry.key, value.join(', '))]),
          );
        }
      }
    }
  }

  walk(null, data, root: true);
  return [if (loose.isNotEmpty) FiguresBlock(null, loose), ...blocks];
}

const _optionKeys = {'status', 'type', 'kind', 'payment_type', 'basis'};

/// A value as it is shown in a table cell or figure.
String reportCell(AppStrings strings, String key, Object? value) {
  if (value == null) return '';
  if (value is Map) {
    // A nested record (stock by status, items and value...) as one short line.
    return value.entries.map((e) {
      final inner = e.value;
      final text = inner is Map
          ? inner.entries
              .map((i) => reportCell(strings, '${i.key}', i.value))
              .join(' / ')
          : reportCell(strings, '${e.key}', inner);
      return '${strings.field('${e.key}')} $text';
    }).join(', ');
  }
  if (value is bool) return strings.word(value ? 'yes' : 'no');
  if (value is int && looksLikeMoney(key)) return formatAmount(value);
  if (value is String && _optionKeys.contains(key)) return strings.option(value);
  return '$value';
}

/// Whether a column holds numbers, so it is right aligned.
bool isNumericColumn(List<List<Object?>> rows, int index) {
  final values = rows.map((r) => r[index]).whereType<Object>().toList();
  return values.isNotEmpty && values.every((v) => v is num);
}
