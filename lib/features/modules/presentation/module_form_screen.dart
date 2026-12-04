import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/field_spec.dart';
import '../domain/form_body.dart';
import '../domain/module_strings.dart';

/// One form for every module. The fields, who may see them and which business
/// options they need all come from the module definition.
class ModuleFormScreen extends ConsumerStatefulWidget {
  const ModuleFormScreen({
    super.key,
    required this.title,
    required this.fields,
    required this.submit,
    this.initial = const {},
    this.preset = const {},
    this.autoUuid = false,
  });

  final String title;
  final List<FieldSpec> fields;

  /// Sends the finished body to the API. Throw [ApiException] to show errors.
  final Future<void> Function(ResourceRepository repository, Map<String, dynamic> body)
      submit;

  /// Starting values, keyed by field key.
  final Map<String, Object?> initial;

  /// Values added to the request that the person does not type.
  final Map<String, dynamic> preset;
  final bool autoUuid;

  @override
  ConsumerState<ModuleFormScreen> createState() => _ModuleFormScreenState();
}

class _ModuleFormScreenState extends ConsumerState<ModuleFormScreen> {
  late final Map<String, Object?> _values;
  final Map<String, String> _errors = {};
  String? _message;
  bool _busy = false;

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

  Future<void> _save() async {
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
      _errors.clear();
      _message = null;
    });

    try {
      await widget.submit(ref.read(resourceRepositoryProvider), body);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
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

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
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
                for (final field in widget.fields)
                  if (_visible(field))
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _fieldWidget(strings, field),
                    ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  key: const Key('form-save'),
                  label: strings.word('save'),
                  busy: _busy,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
        final options = [
          for (final option in field.options)
            if (user?.featureEnabled(field.optionFeatures[option]) ?? true)
              option,
        ];
        final current = _values[field.key];
        return DropdownButtonFormField<String>(
          key: Key('field-${field.key}'),
          initialValue: options.contains(current) ? current as String? : null,
          decoration: InputDecoration(labelText: label, errorText: error),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(strings.option(option))),
          ],
          onChanged: (value) => setState(() => _values[field.key] = value),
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
        return _LookupField(
          key: Key('field-${field.key}'),
          field: field,
          label: label,
          error: error,
          value: _values[field.key],
          onChanged: (value) => setState(() => _values[field.key] = value),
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
        return TextFormField(
          key: Key('field-${field.key}'),
          initialValue: _values[field.key] == null ? '' : '${_values[field.key]}',
          obscureText: field.secret || field.key == 'password',
          minLines: lines ? 2 : 1,
          maxLines: lines ? 4 : 1,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : (lines ? TextInputType.multiline : TextInputType.text),
          decoration: InputDecoration(labelText: label, errorText: error),
          onChanged: (text) => _values[field.key] = text,
        );
    }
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

/// Loads the choices for a lookup from the API (first 100, newest first).
Future<List<Map<String, dynamic>>> _loadChoices(
  WidgetRef ref,
  FieldSpec field,
) async {
  final page = await ref.read(resourceRepositoryProvider).list(
    field.lookupPath!,
    query: const {'per_page': 100},
  );
  return page.items;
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
  late final Future<List<Map<String, dynamic>>> _choices =
      _loadChoices(ref, widget.field);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _choices,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <Map<String, dynamic>>[];
        final current = widget.value is int
            ? widget.value as int
            : int.tryParse('${widget.value ?? ''}');
        final known = items.any((item) => item['id'] == current);
        return DropdownButtonFormField<int>(
          key: ValueKey(known),
          initialValue: known ? current : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: widget.error ??
                (snapshot.hasError ? AppStrings.of(context).genericError : null),
          ),
          items: [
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
  late final Future<List<Map<String, dynamic>>> _choices =
      _loadChoices(ref, widget.field);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = <int>{
      if (widget.value is List)
        for (final id in widget.value as List)
          if (id is int) id,
    };

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _choices,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <Map<String, dynamic>>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.label, style: theme.textTheme.bodyMedium),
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
