import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../auth/domain/auth_user.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import '../domain/modules.dart';
import 'module_list_screen.dart';
import 'report_screen.dart';
import '../../business/presentation/business_logo.dart';

/// A home tile that holds several modules (inventory, production...).
class AreaScreen extends ConsumerWidget {
  const AreaScreen({super.key, required this.title, required this.moduleIds});

  final String title;
  final List<String> moduleIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final strings = AppStrings.of(context);
    final colors = context.domainColors;
    final modules = user == null ? const <ModuleConfig>[] : visibleModules(user, moduleIds);

    return Scaffold(
      appBar: BrandedAppBar(title: title),
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final module in modules) ...[
                  AppListTile(
                    key: Key('module-${module.id}'),
                    icon: module.icon,
                    color: colors.of(module.area),
                    title: strings.moduleTitle(module.id),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => ModuleListScreen(module: module),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The modules in [ids] this person may open, with their business options on.
List<ModuleConfig> visibleModules(AuthUser user, List<String> ids) {
  return [
    for (final id in ids)
      if (Modules.byId(id) case final module? when module.visibleTo(user))
        module,
  ];
}

/// The reports a person may open. Each is a plain API call shown as rows.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  static const _reports = <_Report>[
    _Report('dashboard', 'dashboard', null, null),
    _Report('sales_report', 'reports/sales', 'reports.view', 'reports', dates: true),
    _Report('stock_report', 'reports/stock', 'reports.view', 'reports'),
    _Report(
      'receivables_report',
      'reports/receivables',
      'reports.view',
      'reports',
    ),
    _Report(
      'representatives_report',
      'reports/representatives',
      'reports.view',
      'reports',
      dates: true,
    ),
    _Report(
      'profit_loss',
      'reports/profit-loss',
      'accounts.view',
      'profit_reports',
      dates: true,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final strings = AppStrings.of(context);
    final colors = context.domainColors;

    return Scaffold(
      appBar: BrandedAppBar(title: strings.reports),
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final report in _reports)
                  if (user != null && report.allowedFor(user)) ...[
                    AppListTile(
                      key: Key('report-${report.id}'),
                      icon: Icons.bar_chart,
                      color: colors.stockAndAccounts,
                      title: strings.word(report.id),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => ReportScreen(
                            title: strings.word(report.id),
                            path: report.path,
                            dates: report.dates,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Report {
  const _Report(
    this.id,
    this.path,
    this.permission,
    this.feature, {
    this.dates = false,
  });

  final bool dates;

  final String id;
  final String path;
  final String? permission;
  final String? feature;

  bool allowedFor(AuthUser user) =>
      (permission == null || user.can(permission!)) &&
      user.featureEnabled(feature);
}
