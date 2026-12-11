import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/pull_to_refresh.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import 'record_view.dart';
import '../../../core/pdf/receipt_pdf.dart';
import 'label_printing.dart';
import 'ledger_screen.dart';
import 'module_form_screen.dart';
import 'sale_receipt.dart';
import 'report_screen.dart';
import '../../business/presentation/business_logo.dart';

/// One record with its details, an edit button and the extra actions the
/// person may use (reports, payments, status changes...).
class ModuleDetailScreen extends ConsumerStatefulWidget {
  const ModuleDetailScreen({super.key, required this.module, required this.item});

  final ModuleConfig module;
  final Map<String, dynamic> item;

  @override
  ConsumerState<ModuleDetailScreen> createState() => _ModuleDetailScreenState();
}

class _ModuleDetailScreenState extends ConsumerState<ModuleDetailScreen> {
  late Map<String, dynamic> _item = widget.item;
  bool _loading = true;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload({bool silent = false, bool refresh = false}) async {
    if (refresh) ref.read(resourceRepositoryProvider).clearCache();
    setState(() {
      if (!silent) _loading = true;
      _error = null;
    });
    try {
      final fresh = await ref
          .read(resourceRepositoryProvider)
          .get('${widget.module.path}/${widget.item['id']}');
      if (!mounted) return;
      setState(() {
        _item = fresh.isEmpty ? widget.item : fresh;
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

  Future<void> _printReceipt(ReceiptLayout layout) =>
      printSaleReceipt(ref, _item, layout);

  List<String> _lines(Object? value) =>
      value is List ? [for (final line in value) '$line'] : const <String>[];

  /// Shows what a change did to other records, so nobody is surprised.
  void _toast(ScaffoldMessengerState messenger, String first, List<String> effects) {
    messenger.showSnackBar(
      SnackBar(
        key: const Key('effects-toast'),
        duration: Duration(seconds: effects.isEmpty ? 4 : 10),
        content: Text([first, ...effects.map((line) => '• $line')].join('\n')),
      ),
    );
  }

  /// Asks first, then deletes the record. A module with an impact preview
  /// lists what the delete would change (or what blocks it) in the dialog; the
  /// same list is shown again as a toast once it is done. The API refuses a
  /// record that is still needed and says why.
  Future<void> _delete() async {
    final strings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(resourceRepositoryProvider);
    final path = '${widget.module.path}/${_item['id']}';
    var effects = <String>[];
    var blockers = <String>[];

    if (widget.module.impact) {
      try {
        final report = await repo.get('$path/impact');
        effects = _lines(report['effects']);
        blockers = _lines(report['blockers']);
      } on ApiException catch (error) {
        if (!mounted) return;
        messenger.showSnackBar(SnackBar(content: Text(error.message)));
        return;
      }
      if (!mounted) return;
    }

    final blocked = blockers.isNotEmpty;
    final theme = Theme.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.word('delete')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!blocked) Text(strings.word('delete_confirm')),
              if (blocked) ...[
                Text(
                  strings.word('cannot_delete'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final line in blockers)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
                    child: Text('• $line', key: const Key('delete-blocker')),
                  ),
              ] else if (effects.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  strings.word('delete_affects'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final line in effects)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
                    child: Text('• $line', key: const Key('delete-effect')),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.word(blocked ? 'close' : 'cancel')),
          ),
          if (!blocked)
            FilledButton(
              key: const Key('confirm-delete'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.word('delete')),
            ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      final result = await repo.send('DELETE', path, const {});
      if (!mounted) return;
      final done = _lines(result['effects']);
      _toast(messenger, strings.word('deleted'), done.isEmpty ? effects : done);
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(error.errors.isNotEmpty
              ? error.errors.values.first.join('\n')
              : error.message),
        ),
      );
    }
  }

  Future<void> _openForm(ModuleFormScreen screen) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (saved == true) {
      _changed = true;
      _reload();
    }
  }

  Future<void> _run(ModuleAction action) async {
    final strings = AppStrings.of(context);
    final path = action.path(_item);

    if (action.isReport && action.screen != ActionScreen.report) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => LedgerScreen(
            title: strings.actionLabel(action.id),
            path: path,
            kind: action.screen == ActionScreen.customerLedger
                ? LedgerKind.customer
                : LedgerKind.supplier,
          ),
        ),
      );
      return;
    }

    if (action.isReport) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ReportScreen(
            title: strings.actionLabel(action.id),
            path: path,
            dates: action.dates,
          ),
        ),
      );
      return;
    }

    final preset = action.preset?.call(_item) ?? const <String, dynamic>{};
    if (action.fields.isEmpty) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.actionLabel(action.id)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.word('cancel')),
            ),
            FilledButton(
              key: const Key('confirm-action'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.word('yes')),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
      try {
        await ref
            .read(resourceRepositoryProvider)
            .send(action.method, path, {...preset});
        _changed = true;
        _reload();
      } on ApiException catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }

    await _openForm(
      ModuleFormScreen(
        title: strings.actionLabel(action.id),
        fields: action.fields,
        record: _item,
        preset: preset,
        autoUuid: action.autoUuid,
        offlinePath: action.offline ? path : null,
        submit: (repo, body) =>
            repo.send(action.method, path, body).then((_) {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final user = ref.watch(authControllerProvider).value;
    final module = widget.module;

    final actions = user == null
        ? const <ModuleAction>[]
        : [
            for (final action in module.actions)
              if (action.allowedFor(user)) action,
          ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: BrandedAppBar(
          title: module.title(_item, strings),
          actions: [
            RefreshButton(
              tooltip: strings.word('refresh'),
              onPressed: () => _reload(refresh: true),
            ),
            if (user != null &&
                module.id == 'stock_items' &&
                user.canAny(const ['inventory.view']) &&
                user.featureEnabled('barcode_labels'))
              IconButton(
                key: const Key('detail-print'),
                tooltip: strings.word('print_label'),
                icon: const Icon(Icons.print_outlined),
                onPressed: () async {
                  final id = _item['id'];
                  if (id is! int) return;
                  try {
                    await printLabels(ref, [id]);
                  } on ApiException catch (error) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(error.message)),
                    );
                  }
                },
              ),
            if (user != null &&
                module.id == 'sales' &&
                user.featureEnabled('sale_receipts'))
              PopupMenuButton<ReceiptLayout>(
                key: const Key('detail-receipt'),
                tooltip: strings.word('print_receipt'),
                icon: const Icon(Icons.receipt_long_outlined),
                onSelected: _printReceipt,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    key: const Key('receipt-roll'),
                    value: ReceiptLayout.roll,
                    child: Text(strings.word('receipt_roll')),
                  ),
                  PopupMenuItem(
                    key: const Key('receipt-a4'),
                    value: ReceiptLayout.a4,
                    child: Text(strings.word('receipt_a4')),
                  ),
                ],
              ),
            if (user != null && module.mayDelete(user))
              IconButton(
                key: const Key('detail-delete'),
                tooltip: strings.word('delete'),
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete,
              ),
            if (user != null && module.mayEdit(user))
              IconButton(
                key: const Key('detail-edit'),
                tooltip: strings.word('edit'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _openForm(
                  ModuleFormScreen(
                    title: strings.word('edit'),
                    fields: module.editFields ?? module.fields,
                    initial: _initialValues(),
                    submit: (repo, body) async {
                      final messenger = ScaffoldMessenger.of(context);
                      final result = await repo.send(
                          'PUT', '${module.path}/${_item['id']}', body);
                      final effects = _lines(result['effects']);
                      if (effects.isNotEmpty) {
                        _toast(messenger, strings.word('saved'), effects);
                      }
                    },
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: AlignmentDirectional.topCenter,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
              child: _loading
                  ? const LoadingView()
                  : _error != null
                      ? ErrorView(
                          message: _error!,
                          retryLabel: strings.retry,
                          onRetry: () => _reload(refresh: true),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _reload(silent: true, refresh: true),
                          child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          children: [
                            RecordView(
                              module: module,
                              item: _item,
                              actions: [
                                for (final action in actions)
                                  AppButton(
                                    key: Key('action-${action.id}'),
                                    label: strings.actionLabel(action.id),
                                    quiet: true,
                                    onPressed: () => _run(action),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        ),
            ),
          ),
        ),
      ),
    );
  }

  Map<String, Object?> _initialValues() {
    return {
      for (final field in widget.module.editFields ?? widget.module.fields)
        if (!field.key.contains('.'))
          field.key: field.read != null ? field.read!(_item) : _item[field.key],
    };
  }
}
