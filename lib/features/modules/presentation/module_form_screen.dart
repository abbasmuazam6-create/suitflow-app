import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/field_spec.dart';
import '../domain/field_limits.dart';
import '../domain/form_body.dart';
import '../domain/module_strings.dart';
import '../domain/modules.dart';
import 'barcode_scan_screen.dart';
import 'sale_items_picker.dart';
import 'suit_picker.dart';
import '../../business/presentation/business_logo.dart';
import '../../offline/data/outbox_controller.dart';
import '../../offline/domain/outbox_item.dart';

/// One form for every module. The fields, who may see them and which business
/// options they need all come from the module definition.
class ModuleFormScreen extends ConsumerStatefulWidget {
  const ModuleFormScreen({
    super.key,
    required this.title,
    required this.fields,
    required this.submit,
    this.initial = const {},
    this.record = const {},
    this.preset = const {},
    this.autoUuid = false,
    this.submitAndPrint,
    this.offlinePath,
    this.offlineMethod = 'POST',
  });

  final String title;
  final List<FieldSpec> fields;

  /// Sends the finished body to the API. Throw [ApiException] to show errors.
  final Future<void> Function(ResourceRepository repository, Map<String, dynamic> body)
      submit;

  /// The record an action works on (a sale's suits for a return).
  final Map<String, dynamic> record;

  /// Starting values, keyed by field key.
  final Map<String, Object?> initial;

  /// Values added to the request that the person does not type.
  final Map<String, dynamic> preset;
  final bool autoUuid;

  /// When set (and the person's queue is on), a save that fails for lack of
  /// signal is kept on the phone and uploaded to this path later.
  final String? offlinePath;
  final String offlineMethod;

  /// When set, a second button saves and then runs this (printing the receipt).
  /// A failure after the save must not be thrown, or the person would save twice.
  final Future<void> Function(
    ResourceRepository repository,
    Map<String, dynamic> body,
  )? submitAndPrint;

  @override
  ConsumerState<ModuleFormScreen> createState() => _ModuleFormScreenState();
}

class _ModuleFormScreenState extends ConsumerState<ModuleFormScreen> {
  late final Map<String, Object?> _values;
  final Map<String, String> _errors = {};

  /// Bumped when a scan rewrites a text field, so it shows the new text.
  final Map<String, int> _listVersion = {};
  String? _message;
  bool _busy = false;
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    _values = {...widget.initial};
    for (final field in widget.fields) {
      if (field.type == FieldType.date &&
          field.today &&
          _values[field.key] == null) {
        _values[field.key] = todayIso();
      }
    }
  }

  /// Whether an option's other field is filled in (credit needs a customer).
  bool _optionReady(FieldSpec field, String option) {
    final needs = field.optionNeeds[option];
    return needs == null ||
        FormBody.convert(_fieldFor(needs), _values[needs]) != null;
  }

  FieldSpec _fieldFor(String key) =>
      widget.fields.firstWhere((f) => f.key == key);

  /// Puts a choice back on its first offered option when the field it needed
  /// was emptied (a walk-in sale cannot stay on credit).
  void _settleChoices() {
    for (final field in widget.fields) {
      if (field.type != FieldType.choice || field.optionNeeds.isEmpty) continue;
      final current = _values[field.key];
      if (current != null && !_optionReady(field, '$current')) {
        _values[field.key] = field.options.first;
      }
    }
  }

  void _setLookup(String key, Object? value) {
    setState(() {
      _values[key] = value;
      _settleChoices();
    });
  }

  bool _visible(FieldSpec field) {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return false;
    if (!user.featureEnabled(field.feature)) return false;
    if (field.permission != null && !user.can(field.permission!)) return false;
    final when = field.visibleWhen;
    if (when != null) {
      for (final entry in when.entries) {
        if ('${_values[entry.key] ?? ''}' != entry.value) return false;
      }
    }
    return true;
  }

  Future<void> _save({bool print = false}) async {
    final strings = AppStrings.of(context);
    final errors = <String, String>{};
    for (final field in widget.fields) {
      if (!field.required || !_visible(field)) continue;
      if (FormBody.convert(field, _values[field.key]) == null) {
        errors[field.key] = strings.word('required');
      }
    }
    if (errors.isNotEmpty) {
      setState(() {
        _errors
          ..clear()
          ..addAll(errors);
        _message = null;
      });
      return;
    }

    final body = FormBody.build(
      widget.fields,
      _values,
      isVisible: _visible,
    )..addAll(widget.preset);
    if (widget.autoUuid) body['client_uuid'] = newClientUuid();

    setState(() {
      _busy = true;
      _printing = print;
      _errors.clear();
      _message = null;
    });

    try {
      final repository = ref.read(resourceRepositoryProvider);
      if (print && widget.submitAndPrint != null) {
        await widget.submitAndPrint!(repository, body);
      } else {
        await widget.submit(repository, body);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == null && await _saveOffline(body)) return;
      if (!mounted) return;
      setState(() {
        _busy = false;
        for (final entry in error.errors.entries) {
          _errors[entry.key] = entry.value.first;
        }
        final shown = widget.fields.any((f) => _errors.containsKey(f.key));
        _message = shown && error.errors.isNotEmpty
            ? null
            : (error.errors.isNotEmpty
                ? error.errors.values.first.first
                : error.message);
      });
    }
  }

  /// No signal: keep the record on the phone, tell the person, and close.
  /// Returns false when this form cannot be saved offline.
  Future<bool> _saveOffline(Map<String, dynamic> body) async {
    final user = ref.read(authControllerProvider).value;
    final path = widget.offlinePath;
    if (path == null || user == null || !user.offlineQueueEnabled) return false;
    if (body['client_uuid'] == null) return false;

    final strings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final date = body['sold_on'] ??
        body['received_on'] ??
        body['returned_on'] ??
        '';
    await ref.read(outboxProvider.notifier).enqueue(
          OutboxItem(
            id: '${body['client_uuid']}',
            method: widget.offlineMethod,
            path: path,
            body: body,
            label: '${widget.title}  $date'.trim(),
            createdAt: DateTime.now(),
          ),
        );
    messenger.showSnackBar(
      SnackBar(
        key: const Key('saved-offline'),
        content: Text(strings.word('saved_offline')),
      ),
    );
    navigator.pop(true);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: BrandedAppBar(title: widget.title),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.topCenter,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      if (_message != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: Text(
                            _message!,
                            key: const Key('form-error'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ..._sections(strings),
                    ],
                  ),
                ),
              ),
            ),
            // The save button stays in reach however long the form is.
            Material(
              elevation: 8,
              color: theme.colorScheme.surfaceContainer,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            key: const Key('form-save'),
                            large: true,
                            label: strings.word('save'),
                            busy: _busy && !_printing,
                            onPressed: _busy ? null : _save,
                          ),
                        ),
                        if (widget.submitAndPrint != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppButton(
                              key: const Key('form-save-print'),
                              large: true,
                              quiet: true,
                              label: strings.word('save_and_print'),
                              busy: _busy && _printing,
                              onPressed:
                                  _busy ? null : () => _save(print: true),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The visible fields as cards: the suit picker stands in its own card, the
  /// rest are grouped, with short fields (dates, amounts, choices) in pairs.
  List<Widget> _sections(AppStrings strings) {
    final cards = <Widget>[];
    var group = <FieldSpec>[];

    void flush() {
      if (group.isEmpty) return;
      cards
        ..add(
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _rows(strings, group),
            ),
          ),
        )
        ..add(const SizedBox(height: AppSpacing.md));
      group = [];
    }

    for (final field in widget.fields) {
      if (!_visible(field)) continue;
      if (field.type == FieldType.suitPicker ||
          field.type == FieldType.saleItems) {
        flush();
        cards
          ..add(AppCard(child: _fieldWidget(strings, field)))
          ..add(const SizedBox(height: AppSpacing.md));
      } else {
        group.add(field);
      }
    }
    flush();
    return cards;
  }

  static bool _short(FieldSpec field) => switch (field.type) {
        FieldType.date ||
        FieldType.money ||
        FieldType.integer ||
        FieldType.decimal ||
        FieldType.choice =>
          true,
        _ => false,
      };

  List<Widget> _rows(AppStrings strings, List<FieldSpec> fields) {
    final rows = <Widget>[];
    var i = 0;
    while (i < fields.length) {
      final field = fields[i];
      final next = i + 1 < fields.length ? fields[i + 1] : null;
      final pair = _short(field) && next != null && _short(next);
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: pair
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _fieldWidget(strings, field)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: _fieldWidget(strings, next)),
                  ],
                )
              : _fieldWidget(strings, field),
        ),
      );
      i += pair ? 2 : 1;
    }
    return rows;
  }

  Widget _fieldWidget(AppStrings strings, FieldSpec field) {
    final label = strings.field(field.labelKey);
    final error = _errors[field.key];

    switch (field.type) {
      case FieldType.flag:
        return SwitchListTile(
          key: Key('field-${field.key}'),
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: _values[field.key] == true,
          onChanged: (on) => setState(() => _values[field.key] = on),
        );
      case FieldType.choice:
        final user = ref.read(authControllerProvider).value;
        final allowed = [
          for (final option in field.options)
            if (user?.featureEnabled(field.optionFeatures[option]) ?? true)
              option,
        ];
        final options = [
          for (final option in allowed)
            if (_optionReady(field, option)) option,
        ];
        final current = _values[field.key];
        // A new key makes the dropdown start again when its choices change.
        return KeyedSubtree(
          key: ValueKey('${field.key}_${options.join(',')}_$current'),
          child: DropdownButtonFormField<String>(
            key: Key('field-${field.key}'),
            isExpanded: true,
            initialValue: options.contains(current) ? current as String? : null,
            decoration: InputDecoration(
              labelText: label,
              errorText: error,
              helperText: options.length < allowed.length
                  ? strings.word('walk_in_cash_only')
                  : null,
              helperMaxLines: 3,
            ),
            items: [
              for (final option in options)
                DropdownMenuItem(
                  value: option,
                  child: Text(strings.option(option)),
                ),
            ],
            onChanged: (value) => setState(() => _values[field.key] = value),
          ),
        );
      case FieldType.date:
        final text = '${_values[field.key] ?? ''}';
        return InkWell(
          key: Key('field-${field.key}'),
          onTap: () => _pickDate(field),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              errorText: error,
              suffixIcon: const Icon(Icons.calendar_today_outlined),
            ),
            child: Text(text),
          ),
        );
      case FieldType.lookup:
        final picked = _values[field.key];
        final lookup = _LookupField(
          key: Key('field-${field.key}'),
          field: field,
          label: label,
          error: error,
          value: picked,
          onChanged: (value) => _setLookup(field.key, value),
        );
        if (field.summaryPath == null || picked is! int) return lookup;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            lookup,
            const SizedBox(height: AppSpacing.sm),
            _SummaryCard(
              key: ValueKey('summary-${field.key}-$picked'),
              path: field.summaryPath!.replaceFirst('{id}', '$picked'),
              keys: field.summaryKeys,
            ),
          ],
        );
      case FieldType.multiLookup:
        return _MultiLookupField(
          key: Key('field-${field.key}'),
          field: field,
          label: label,
          error: error,
          value: _values[field.key],
          onChanged: (value) => setState(() => _values[field.key] = value),
        );
      case FieldType.suitPicker:
        final user = ref.read(authControllerProvider).value;
        return SuitPicker(
          key: Key('field-${field.key}'),
          label: label,
          error: _errors['items'] ?? _errors['lines'] ?? _errors['barcodes'] ?? error,
          value: _values[field.key],
          barcodesEnabled: user?.featureEnabled('barcode_labels') ?? false,
          status: _values['type'] == 'return'
              ? 'with_representative'
              : 'in_warehouse',
          representativeId: _values['representative_id'] is int
              ? _values['representative_id'] as int
              : null,
          onChanged: (value) => setState(() => _values[field.key] = value),
        );
      case FieldType.saleItems:
        final user = ref.read(authControllerProvider).value;
        return SaleItemsPicker(
          key: Key('field-${field.key}'),
          label: label,
          error: _errors[field.key] ?? error,
          items: [
            for (final item in (widget.record['items'] as List? ?? const []))
              if (item is Map) Map<String, dynamic>.from(item),
          ],
          selected: {
            for (final id in (_values[field.key] as List? ?? const []))
              if (id is int) id,
          },
          scanEnabled: user?.featureEnabled('barcode_labels') ?? false,
          onChanged: (ids) =>
              setState(() => _values[field.key] = ids.toList()),
        );
      case FieldType.text:
      case FieldType.multiline:
      case FieldType.integer:
      case FieldType.money:
      case FieldType.decimal:
      case FieldType.textList:
      case FieldType.intList:
        final numeric = field.type == FieldType.integer ||
            field.type == FieldType.money ||
            field.type == FieldType.decimal;
        final lines = field.type == FieldType.multiline ||
            field.type == FieldType.textList;
        final version = _listVersion[field.key] ?? 0;
        return TextFormField(
          key: Key(
            version == 0 ? 'field-${field.key}' : 'field-${field.key}-$version',
          ),
          initialValue: _values[field.key] == null ? '' : '${_values[field.key]}',
          obscureText: field.secret || field.key == 'password',
          minLines: lines ? 2 : 1,
          maxLines: lines ? 4 : 1,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : (lines ? TextInputType.multiline : TextInputType.text),
          inputFormatters: FieldLimits.forType(
            field.type,
            secret: field.secret || field.key == 'password',
          ),
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            suffixIcon: field.type == FieldType.textList
                ? IconButton(
                    key: Key('scan-${field.key}'),
                    tooltip: strings.word('scan'),
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () => _scanInto(field),
                  )
                : null,
          ),
          onChanged: (text) => _values[field.key] = text,
        );
    }
  }

  /// Codes scanned with the camera are added to a barcode text field.
  Future<void> _scanInto(FieldSpec field) async {
    final current = FormBody.splitList('${_values[field.key] ?? ''}');
    final codes = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(builder: (_) => BarcodeScanScreen(initial: current)),
    );
    if (codes == null || !mounted) return;
    setState(() {
      _values[field.key] = codes.join('\n');
      _listVersion[field.key] = (_listVersion[field.key] ?? 0) + 1;
    });
  }

  Future<void> _pickDate(FieldSpec field) async {
    final current = DateTime.tryParse('${_values[field.key] ?? ''}');
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _values[field.key] = isoDate(picked));
    }
  }
}

/// Loads the choices for a lookup from the API (first 100).
Future<List<Map<String, dynamic>>> _loadChoices(
  WidgetRef ref,
  FieldSpec field,
) async {
  final page = await ref.read(resourceRepositoryProvider).list(
    field.lookupPath!,
    query: {'per_page': 100, ...field.lookupQuery},
  );
  return page.items;
}

/// Opens the add form of the module behind a lookup, so a new customer,
/// supplier or product can be created without leaving the sale or purchase.
/// Returns the ids that did not exist before.
Future<Set<int>> _quickAdd(
  BuildContext context,
  WidgetRef ref,
  FieldSpec field,
  Set<int> known,
) async {
  final module = Modules.byPath(field.lookupPath);
  if (module == null) return {};
  final strings = AppStrings.of(context);
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => ModuleFormScreen(
        title: '${strings.word('add_new')}: ${strings.moduleTitle(module.id)}',
        fields: module.fields,
        autoUuid: module.autoUuid,
        submit: (repo, body) =>
            repo.send('POST', module.path, body).then((_) {}),
      ),
    ),
  );
  if (saved != true) return {};
  final fresh = await _loadChoices(ref, field);
  return {
    for (final item in fresh)
      if (item['id'] is int && !known.contains(item['id'])) item['id'] as int,
  };
}

bool _mayQuickAdd(WidgetRef ref, FieldSpec field) {
  final module = Modules.byPath(field.lookupPath);
  final user = ref.read(authControllerProvider).value;
  return field.quickAdd &&
      module != null &&
      user != null &&
      module.mayCreate(user);
}

class _LookupField extends ConsumerStatefulWidget {
  const _LookupField({
    super.key,
    required this.field,
    required this.label,
    required this.value,
    required this.onChanged,
    this.error,
  });

  final FieldSpec field;
  final String label;
  final String? error;
  final Object? value;
  final ValueChanged<int?> onChanged;

  @override
  ConsumerState<_LookupField> createState() => _LookupFieldState();
}

class _LookupFieldState extends ConsumerState<_LookupField> {
  late Future<List<Map<String, dynamic>>> _choices =
      _loadChoices(ref, widget.field);
  Set<int> _known = {};

  Future<void> _add() async {
    final added = await _quickAdd(context, ref, widget.field, _known);
    if (!mounted) return;
    setState(() {
      _choices = _loadChoices(ref, widget.field);
    });
    if (added.isNotEmpty) widget.onChanged(added.first);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _choices,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <Map<String, dynamic>>[];
        _known = {
          for (final item in items)
            if (item['id'] is int) item['id'] as int,
        };
        final current = widget.value is int
            ? widget.value as int
            : int.tryParse('${widget.value ?? ''}');
        final known = items.any((item) => item['id'] == current);
        final dropdown = DropdownButtonFormField<int>(
          key: ValueKey('${known}_${items.length}'),
          initialValue: known ? current : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: widget.error ??
                (snapshot.hasError ? strings.genericError : null),
          ),
          items: [
            if (widget.field.walkIn)
              DropdownMenuItem<int>(
                value: null,
                child: Text(strings.word('walk_in')),
              ),
            for (final item in items)
              if (item['id'] is int)
                DropdownMenuItem(
                  value: item['id'] as int,
                  child: Text(
                    '${item[widget.field.lookupLabel] ?? item['id']}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
          onChanged: widget.onChanged,
        );

        if (!_mayQuickAdd(ref, widget.field)) return dropdown;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: dropdown),
            const SizedBox(width: AppSpacing.sm),
            IconButton.filledTonal(
              key: Key('quick-add-${widget.field.key}'),
              tooltip: strings.word('add_new'),
              icon: const Icon(Icons.add),
              style: IconButton.styleFrom(
                minimumSize: const Size.square(AppSizes.buttonHeight),
              ),
              onPressed: _add,
            ),
          ],
        );
      },
    );
  }
}

class _MultiLookupField extends ConsumerStatefulWidget {
  const _MultiLookupField({
    super.key,
    required this.field,
    required this.label,
    required this.value,
    required this.onChanged,
    this.error,
  });

  final FieldSpec field;
  final String label;
  final String? error;
  final Object? value;
  final ValueChanged<List<int>> onChanged;

  @override
  ConsumerState<_MultiLookupField> createState() => _MultiLookupFieldState();
}

class _MultiLookupFieldState extends ConsumerState<_MultiLookupField> {
  late Future<List<Map<String, dynamic>>> _choices =
      _loadChoices(ref, widget.field);
  Set<int> _known = {};

  Set<int> get _selected => {
        if (widget.value is List)
          for (final id in widget.value as List)
            if (id is int) id,
      };

  Future<void> _add() async {
    final added = await _quickAdd(context, ref, widget.field, _known);
    if (!mounted) return;
    setState(() {
      _choices = _loadChoices(ref, widget.field);
    });
    if (added.isNotEmpty) widget.onChanged({..._selected, ...added}.toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final selected = _selected;

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _choices,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <Map<String, dynamic>>[];
        _known = {
          for (final item in items)
            if (item['id'] is int) item['id'] as int,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.label, style: theme.textTheme.bodyMedium),
                ),
                if (_mayQuickAdd(ref, widget.field))
                  IconButton.filledTonal(
                    key: Key('quick-add-${widget.field.key}'),
                    tooltip: strings.word('add_new'),
                    icon: const Icon(Icons.add),
                    onPressed: _add,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final item in items)
                  if (item['id'] is int)
                    FilterChip(
                      label: Text(
                        '${item[widget.field.lookupLabel] ?? item['id']}',
                      ),
                      selected: selected.contains(item['id']),
                      onSelected: (on) {
                        final next = {...selected};
                        on ? next.add(item['id'] as int) : next.remove(item['id']);
                        widget.onChanged(next.toList());
                      },
                    ),
              ],
            ),
            if (widget.error != null)
              Text(
                widget.error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A quick reminder under a picked record: a few figures loaded from the API
/// (what a representative collected and earned, for instance). It stays out of
/// the way: while loading, or when the person may not see the figures, nothing
/// is drawn.
class _SummaryCard extends ConsumerStatefulWidget {
  const _SummaryCard({super.key, required this.path, required this.keys});

  final String path;
  final Map<String, String> keys;

  @override
  ConsumerState<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends ConsumerState<_SummaryCard> {
  late final Future<Map<String, dynamic>?> _data = _load();

  Future<Map<String, dynamic>?> _load() async {
    try {
      return await ref.read(resourceRepositoryProvider).get(widget.path);
    } on ApiException {
      return null;
    }
  }

  Object? _dig(Map<String, dynamic> data, String path) {
    Object? current = data;
    for (final part in path.split('.')) {
      if (current is Map) {
        current = current[part];
      } else {
        return null;
      }
    }
    return current;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return FutureBuilder<Map<String, dynamic>?>(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null || data.isEmpty) return const SizedBox.shrink();
        final rows = [
          for (final entry in widget.keys.entries)
            if (_dig(data, entry.value) is num) (entry.key, _dig(data, entry.value) as num),
        ];
        if (rows.isEmpty) return const SizedBox.shrink();

        return Container(
          key: const Key('form-summary'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.word('account_summary'),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final (key, value) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs / 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.field(key),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        formatAmount(value),
                        key: Key('summary-$key'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
