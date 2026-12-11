import 'package:flutter/material.dart';

import '../../auth/domain/auth_user.dart';
import 'home_sections.dart';

/// A bottom-bar destination that gathers related home sections.
class NavGroup {
  const NavGroup({
    required this.id,
    required this.icon,
    required this.sections,
  });

  final String id;
  final IconData icon;

  /// Ids of [HomeSection]s that belong here.
  final List<String> sections;

  List<HomeSection> visibleFor(AuthUser user) => [
        for (final section in HomeSections.visibleFor(user))
          if (sections.contains(section.id)) section,
      ];
}

abstract final class NavGroups {
  static const all = <NavGroup>[
    NavGroup(
      id: 'sell',
      icon: Icons.storefront_outlined,
      sections: [
        'sales',
        'customers',
        'representatives',
        'villages',
        'purchases',
        'suppliers',
      ],
    ),
    NavGroup(
      id: 'stock',
      icon: Icons.inventory_2_outlined,
      sections: ['inventory', 'distribution', 'production'],
    ),
    NavGroup(
      id: 'money',
      icon: Icons.account_balance_wallet_outlined,
      sections: ['recoveries', 'accounts', 'commission', 'reports'],
    ),
    NavGroup(
      id: 'more',
      icon: Icons.grid_view_rounded,
      sections: ['users', 'business', 'settings'],
    ),
  ];

  /// The groups that have something this person may open.
  static List<NavGroup> visibleFor(AuthUser user) => [
        for (final group in all)
          if (group.visibleFor(user).isNotEmpty) group,
      ];
}
