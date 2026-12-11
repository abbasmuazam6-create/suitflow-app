import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/floating_nav_bar.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../modules/domain/module_strings.dart';
import '../domain/nav_groups.dart';
import '../../offline/presentation/outbox_runner.dart';
import 'home_screen.dart';
import 'hub_screen.dart';

/// Home plus the bottom bar. The bar only lists the groups the person may
/// open, so a role with little access sees little.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const SizedBox.shrink();

    final strings = AppStrings.of(context);
    final groups = NavGroups.visibleFor(user);
    final index = _index.clamp(0, groups.length);

    final destinations = [
      NavDestination(
        id: 'home',
        icon: Icons.home_outlined,
        label: strings.word('nav_home'),
      ),
      for (final group in groups)
        NavDestination(
          id: group.id,
          icon: group.icon,
          label: strings.word('nav_${group.id}'),
        ),
    ];

    return OutboxRunner(
      child: Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: index,
        children: [
          const HomeScreen(),
          for (final group in groups) HubScreen(group: group),
        ],
      ),
      bottomNavigationBar: groups.isEmpty
          ? null
          : FloatingNavBar(
              destinations: destinations,
              selected: index,
              onSelect: (value) => setState(() => _index = value),
            ),
    ),
    );
  }
}
