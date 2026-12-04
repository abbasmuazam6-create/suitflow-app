import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/language_button.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../modules/presentation/area_screen.dart';
import '../../modules/presentation/module_list_screen.dart';
import '../domain/home_sections.dart';

/// The home screen is the same for every role; what it lists comes from the
/// permissions the API returned for the signed-in person.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, AuthUser user, HomeSection section) {
    final strings = AppStrings.of(context);
    final Widget screen;
    if (section.modules.isEmpty) {
      screen = const ReportsScreen();
    } else {
      final modules = visibleModules(user, section.modules);
      screen = modules.length == 1
          ? ModuleListScreen(module: modules.first)
          : AreaScreen(title: section.title(strings), moduleIds: section.modules);
    }
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const SizedBox.shrink();

    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final colors = context.domainColors;
    final sections = HomeSections.visibleFor(user);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.appName),
        actions: [
          const LanguageButton(),
          IconButton(
            tooltip: strings.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  strings.welcome(user.name),
                  style: theme.textTheme.headlineSmall,
                ),
                if (user.businessName != null)
                  Text(user.businessName!, style: theme.textTheme.bodyMedium),
                if (user.roles.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final role in user.roles) Chip(label: Text(role)),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                if (sections.isEmpty)
                  SizedBox(
                    height: AppSizes.emptyAreaHeight,
                    child: EmptyView(message: strings.noAccess),
                  )
                else
                  for (final section in sections) ...[
                    AppListTile(
                      key: Key('section-${section.id}'),
                      icon: section.icon,
                      color: colors.of(section.area),
                      title: section.title(strings),
                      onTap: () => _open(context, user, section),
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
