import 'package:flutter/widgets.dart' show IconData;

import '../../../app/theme/app_colors.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/format.dart';
import '../../auth/domain/auth_user.dart';
import 'field_spec.dart';

typedef ItemText = String Function(Map<String, dynamic> item, AppStrings s);

/// Quick choices that filter a list by one API parameter.
class QuickFilter {
  const QuickFilter(this.param, this.options);

  final String param;

  /// API value mapped to the word key shown on the chip.
  final Map<String, String> options;
}

/// Whose account a ledger screen shows.
enum LedgerKind { customer, supplier }

/// The screen an action opens when it only reads (GET).
enum ActionScreen { report, customerLedger, supplierLedger }

/// An extra thing a person can do with one record: open a report about it
/// (GET) or send a form (POST/PUT).
class ModuleAction {
  const ModuleAction({
    required this.id,
    required this.method,
    required this.path,
    required this.anyOf,
    this.fields = const [],
    this.feature,
    this.preset,
    this.autoUuid = false,
    this.screen = ActionScreen.report,
    this.dates = false,
  });

  final String id;
  final String method;
  final String Function(Map<String, dynamic> item) path;
  final List<String> anyOf;
  final List<FieldSpec> fields;
  final String? feature;

  /// Values sent with the form that the person does not type (e.g. the id).
  final Map<String, dynamic> Function(Map<String, dynamic> item)? preset;
  final bool autoUuid;
  final ActionScreen screen;

  /// A report that takes a `from` and `to` date range.
  final bool dates;

  bool get isReport => method == 'GET';

  bool allowedFor(AuthUser user) =>
      user.canAny(anyOf) && user.featureEnabled(feature);
}

/// One business area of the app (customers, sales, expenses...) described as
/// data. The same list, form and detail screens show all of them.
class ModuleConfig {
  const ModuleConfig({
    required this.id,
    required this.path,
    required this.icon,
    required this.area,
    required this.viewAny,
    required this.title,
    required this.subtitle,
    this.feature,
    this.manageAny = const [],
    this.fields = const [],
    this.actions = const [],
    this.searchable = false,
    this.canCreate = true,
    this.canEdit = true,
    this.hasDetail = true,
    this.autoUuid = false,
    this.dateFilter = false,
    this.quickFilters = const [],
  });

  final String id;
  final String path;
  final IconData icon;
  final DomainRole area;
  final List<String> viewAny;
  final ItemText title;
  final ItemText subtitle;
  final String? feature;
  final List<String> manageAny;
  final List<FieldSpec> fields;
  final List<ModuleAction> actions;
  final bool searchable;
  final bool canCreate;
  final bool canEdit;

  /// Whether `GET path/{id}` exists. Logs and movements are list-only.
  final bool hasDetail;

  /// The list can be limited to a date range (`from` and `to`).
  final bool dateFilter;

  /// Quick choices shown as chips above the list.
  final List<QuickFilter> quickFilters;

  /// Add a `client_uuid` to new records so a retried upload is saved once.
  final bool autoUuid;

  bool visibleTo(AuthUser user) =>
      user.canAny(viewAny) && user.featureEnabled(feature);

  bool mayCreate(AuthUser user) =>
      canCreate && fields.isNotEmpty && user.canAny(manageAny);

  bool mayEdit(AuthUser user) =>
      canEdit && fields.isNotEmpty && user.canAny(manageAny);
}

String text(Object? value) => value == null ? '' : '$value';

String joinParts(Iterable<String> parts) =>
    parts.where((part) => part.trim().isNotEmpty).join(' · ');

String money(Object? value) => value is num ? formatAmount(value) : '';
