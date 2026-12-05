import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

class NavDestination {
  const NavDestination({
    required this.id,
    required this.icon,
    required this.label,
  });

  final String id;
  final IconData icon;
  final String label;
}

/// A rounded bar floating above the content. The open destination is shown as
/// a dark circle with its name.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onSelect,
  });

  final List<NavDestination> destinations;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // `heightFactor: 1` keeps the bar as tall as its content; a plain Center
    // would fill all the height the Scaffold offers and cover the screen.
    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Material(
              elevation: 6,
              shadowColor: AppColors.midnight.withValues(alpha: 0.3),
              color: isDark ? AppColors.darkNav : AppColors.mint,
              shape: const StadiumBorder(),
              child: SizedBox(
                height: AppSizes.navHeight,
                child: Row(
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      Expanded(
                        child: _Item(
                          key: Key('nav-${destinations[i].id}'),
                          destination: destinations[i],
                          selected: i == selected,
                          onTap: () => onSelect(i),
                        ),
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
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = isDark ? theme.colorScheme.onSurface : AppColors.midnight;

    return InkResponse(
      onTap: onTap,
      child: Center(
        child: selected
            ? Container(
                width: AppSizes.navCircle + AppSpacing.md,
                height: AppSizes.navCircle + AppSpacing.md,
                decoration: const BoxDecoration(
                  color: AppColors.navSelected,
                  shape: BoxShape.circle,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      destination.icon,
                      color: AppColors.onHeader,
                      size: AppSizes.statIcon,
                    ),
                    Text(
                      destination.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.onHeader,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(destination.icon, color: ink),
                  Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: ink),
                  ),
                ],
              ),
      ),
    );
  }
}
