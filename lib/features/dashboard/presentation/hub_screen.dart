import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../modules/domain/module_strings.dart';
import '../domain/nav_groups.dart';
import 'home_screen.dart';

/// One bottom-bar destination: the sections of a group, as a list.
class HubScreen extends ConsumerWidget {
  const HubScreen({super.key, required this.group});

  final NavGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const SizedBox.shrink();

    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final colors = context.domainColors;
    final sections = group.visibleFor(user);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          GradientHeader(
            child: Text(
              strings.word('nav_${group.id}'),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: AppColors.onHeader,
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: sections.isEmpty
                    ? SizedBox(
                        height: AppSizes.emptyAreaHeight,
                        child: EmptyView(message: strings.noAccess),
                      )
                    : Column(
                        children: [
                          for (final section in sections) ...[
                            AppListTile(
                              key: Key('hub-${section.id}'),
                              icon: section.icon,
                              color: colors.of(section.area),
                              title: section.title(strings),
                              onTap: () =>
                                  openHomeSection(context, user, section),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                          const SizedBox(height: AppSizes.navHeight),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
