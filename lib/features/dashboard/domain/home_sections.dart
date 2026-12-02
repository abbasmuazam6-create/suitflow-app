import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/l10n/app_strings.dart';
import '../../auth/domain/auth_user.dart';

/// One tile on the home screen. It shows when the person holds any of
/// [anyOf]; permissions come from the API, so what a role sees is data.
class HomeSection {
  const HomeSection({
    required this.id,
    required this.icon,
    required this.area,
    required this.anyOf,
    required this.title,
  });

  final String id;
  final IconData icon;
  final DomainRole area;
  final List<String> anyOf;
  final String Function(AppStrings strings) title;
}

abstract final class HomeSections {
  static final all = <HomeSection>[
    HomeSection(
      id: 'sales',
      icon: Icons.point_of_sale,
      area: DomainRole.trading,
      anyOf: const ['sales.view_own', 'sales.view_all', 'sales.create'],
      title: (s) => s.sales,
    ),
    HomeSection(
      id: 'purchases',
      icon: Icons.shopping_cart_outlined,
      area: DomainRole.trading,
      anyOf: const ['purchases.view', 'purchases.create'],
      title: (s) => s.purchases,
    ),
    HomeSection(
      id: 'suppliers',
      icon: Icons.local_shipping_outlined,
      area: DomainRole.trading,
      anyOf: const ['suppliers.view'],
      title: (s) => s.suppliers,
    ),
    HomeSection(
      id: 'customers',
      icon: Icons.people_outline,
      area: DomainRole.trading,
      anyOf: const ['customers.view'],
      title: (s) => s.customers,
    ),
    HomeSection(
      id: 'representatives',
      icon: Icons.groups_outlined,
      area: DomainRole.trading,
      anyOf: const ['representatives.view'],
      title: (s) => s.representatives,
    ),
    HomeSection(
      id: 'villages',
      icon: Icons.location_city_outlined,
      area: DomainRole.trading,
      anyOf: const ['villages.view'],
      title: (s) => s.villages,
    ),
    HomeSection(
      id: 'production',
      icon: Icons.precision_manufacturing_outlined,
      area: DomainRole.manufacturing,
      anyOf: const ['production.view', 'production.manage'],
      title: (s) => s.production,
    ),
    HomeSection(
      id: 'inventory',
      icon: Icons.inventory_2_outlined,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['inventory.view'],
      title: (s) => s.inventory,
    ),
    HomeSection(
      id: 'distribution',
      icon: Icons.swap_horiz,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['distribution.view', 'distribution.issue'],
      title: (s) => s.distribution,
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
    ),
    HomeSection(
      id: 'accounts',
      icon: Icons.account_balance_wallet_outlined,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['accounts.view', 'accounts.view_own'],
      title: (s) => s.accounts,
    ),
    HomeSection(
      id: 'commission',
      icon: Icons.percent,
      area: DomainRole.stockAndAccounts,
      anyOf: const ['commission.view'],
      title: (s) => s.commission,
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
    ),
    HomeSection(
      id: 'settings',
      icon: Icons.settings_outlined,
      area: DomainRole.trading,
      anyOf: const ['settings.view'],
      title: (s) => s.settings,
    ),
  ];

  static List<HomeSection> visibleFor(AuthUser user) =>
      all.where((section) => user.canAny(section.anyOf)).toList();
}
