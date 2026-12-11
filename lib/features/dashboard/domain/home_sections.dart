import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/l10n/app_strings.dart';
import '../../auth/domain/auth_user.dart';
import '../../business/presentation/business_profile_screen.dart';
import '../../modules/domain/module_strings.dart';
import '../../modules/domain/modules.dart';

/// One tile on the home screen. It shows when the person holds any of
/// [anyOf]; permissions come from the API, so what a role sees is data.
class HomeSection {
  const HomeSection({
    required this.id,
    required this.icon,
    required this.area,
    required this.anyOf,
    required this.title,
    this.modules = const [],
    this.builder,
  });

  final String id;
  final IconData icon;
  final DomainRole area;
  final List<String> anyOf;
  final String Function(AppStrings strings) title;

  /// Module ids (see `Modules`) this tile opens. Empty for the reports tile.
  final List<String> modules;

  /// A tile that opens its own screen instead of modules or reports.
  final Widget Function()? builder;
}

abstract final class HomeSections {
  static final all = <HomeSection>[
    HomeSection(
      id: 'sales',
      icon: Icons.point_of_sale,
      area: DomainRole.trading,
      anyOf: const ['sales.view_own', 'sales.view_all', 'sales.create'],
      title: (s) => s.sales,
      modules: const ['sales'],
    ),
    HomeSection(
      id: 'purchases',
      icon: Icons.shopping_cart_outlined,
      area: DomainRole.trading,
      anyOf: const ['purchases.view', 'purchases.create'],
      title: (s) => s.purchases,
      modules: const ['purchases'],
    ),
    HomeSection(
      id: 'suppliers',
      icon: Icons.local_shipping_outlined,
      area: DomainRole.trading,
      anyOf: const ['suppliers.view'],
      title: (s) => s.suppliers,
      modules: const ['suppliers'],
    ),
    HomeSection(
      id: 'customers',
      icon: Icons.people_outline,
      area: DomainRole.trading,
      anyOf: const ['customers.view'],
      title: (s) => s.customers,
      modules: const ['customers'],
    ),
    HomeSection(
      id: 'representatives',
      icon: Icons.groups_outlined,
      area: DomainRole.trading,
      anyOf: const ['representatives.view'],
      title: (s) => s.representatives,
      modules: const ['representatives'],
    ),
    HomeSection(
      id: 'villages',
      icon: Icons.location_city_outlined,
      area: DomainRole.trading,
      anyOf: const ['villages.view'],
      title: (s) => s.villages,
      modules: const ['villages'],
    ),
    HomeSection(
      id: 'production',
      icon: Icons.precision_manufacturing_outlined,
      area: DomainRole.manufacturing,
      anyOf: const ['production.view', 'production.manage'],
      title: (s) => s.production,
      modules: const ['batches', 'stages'],
    ),
    HomeSection(
      id: 'inventory',
      icon: Icons.inventory_2_outlined,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['inventory.view'],
      title: (s) => s.inventory,
      modules: const ['stock_items', 'products', 'fabrics', 'stock_movements'],
    ),
    HomeSection(
      id: 'distribution',
      icon: Icons.swap_horiz,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['distribution.view', 'distribution.issue'],
      title: (s) => s.distribution,
      modules: const ['distribution'],
    ),
    HomeSection(
      id: 'recoveries',
      icon: Icons.payments_outlined,
      area: DomainRole.stockAndAccounts,
      anyOf: const [
        'recoveries.view_own',
        'recoveries.view_all',
        'recoveries.create',
      ],
      title: (s) => s.recoveries,
      modules: const ['recoveries'],
    ),
    HomeSection(
      id: 'accounts',
      icon: Icons.account_balance_wallet_outlined,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['accounts.view', 'accounts.view_own'],
      title: (s) => s.accounts,
      modules: const ['settlements', 'expenses'],
    ),
    HomeSection(
      id: 'commission',
      icon: Icons.percent,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['commission.view'],
      title: (s) => s.commission,
      modules: const ['commission_rules'],
    ),
    HomeSection(
      id: 'reports',
      icon: Icons.bar_chart,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['reports.view'],
      title: (s) => s.reports,
    ),
    HomeSection(
      id: 'users',
      icon: Icons.manage_accounts_outlined,
      area: DomainRole.trading,
      anyOf: const ['users.view'],
      title: (s) => s.users,
      modules: const ['users'],
    ),
    HomeSection(
      id: 'business',
      icon: Icons.storefront_outlined,
      area: DomainRole.trading,
      anyOf: const ['settings.view', 'settings.manage'],
      title: (s) => s.word('business_profile'),
      builder: BusinessProfileScreen.new,
    ),
    HomeSection(
      id: 'settings',
      icon: Icons.settings_outlined,
      area: DomainRole.trading,
      anyOf: const ['audit.view'],
      title: (s) => s.settings,
      modules: const ['audit'],
    ),
  ];

  /// Tiles the person may open: they hold a permission for it and, for tiles
  /// that open modules, at least one of those modules has its business option
  /// switched on.
  static List<HomeSection> visibleFor(AuthUser user) {
    return all.where((section) {
      if (!user.canAny(section.anyOf)) return false;
      if (section.modules.isEmpty) return true;
      return section.modules.any((id) => Modules.byId(id)?.visibleTo(user) ?? false);
    }).toList();
  }
}
