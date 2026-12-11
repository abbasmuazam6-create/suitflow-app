import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/resource_repository.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/pull_to_refresh.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/language_button.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/domain/auth_user.dart';
import '../../modules/domain/module_strings.dart';
import '../../modules/domain/modules.dart';
import '../../modules/presentation/area_screen.dart';
import '../../modules/presentation/module_form_screen.dart';
import '../../modules/presentation/module_list_screen.dart';
import '../../business/presentation/business_logo.dart';
import '../data/dashboard_provider.dart';
import '../domain/home_sections.dart';
import 'dashboard_view.dart';
import '../../offline/presentation/outbox_banner.dart';

/// Opens what a home section holds: a report list, one module or a menu of
/// modules.
void openHomeSection(BuildContext context, AuthUser user, HomeSection section) {
  final strings = AppStrings.of(context);
  final Widget screen;
  if (section.builder != null) {
    screen = section.builder!();
  } else if (section.modules.isEmpty) {
    screen = const ReportsScreen();
  } else {
    final modules = visibleModules(user, section.modules);
    screen = modules.length == 1
        ? ModuleListScreen(module: modules.first)
        : AreaScreen(title: section.title(strings), moduleIds: section.modules);
  }
  Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => screen));
}

/// The home screen is the same for every role; what it lists comes from the
/// permissions the API returned for the signed-in person.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Modules a person can start a record in straight from the home screen.
  static const _quickModules = ['sales', 'recoveries', 'purchases', 'expenses'];

  void _quick(BuildContext context, WidgetRef ref, String id) {
    final module = Modules.byId(id);
    if (module == null) return;
    final strings = AppStrings.of(context);
    Navigator.of(context)
        .push<bool>(
          MaterialPageRoute(
            builder: (_) => ModuleFormScreen(
              title: strings.moduleTitle(module.id),
              fields: module.fields,
              autoUuid: module.autoUuid,
              offlinePath: module.offline ? module.path : null,
              submit: (repo, body) =>
                  repo.send('POST', module.path, body).then((_) {}),
            ),
          ),
        )
        .then((saved) {
      if (saved == true) ref.invalidate(dashboardProvider);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const SizedBox.shrink();

    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final colors = context.domainColors;
    final sections = HomeSections.visibleFor(user);
    final dashboard = ref.watch(dashboardProvider);
    final quick = [
      for (final id in _quickModules)
        if (Modules.byId(id) case final module?)
          if (module.visibleTo(user) && module.mayCreate(user)) module,
    ];

    void reload() {
      ref.read(resourceRepositoryProvider).clearCache();
      ref.invalidate(dashboardProvider);
    }

    Future<void> refresh() async {
      reload();
      try {
        await ref.read(dashboardProvider.future);
      } catch (_) {
        // The error is shown on the page itself.
      }
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            GradientHeader(
              child: Theme(
                data: AppTheme.onHeader(theme),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (user.profile != null) ...[
                          const BusinessLogo(size: AppSizes.homeLogo),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.welcome(user.name),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: AppColors.onHeader,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (user.businessName != null)
                                Text(
                                  user.businessName!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: AppColors.onHeaderMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        RefreshButton(
                          tooltip: strings.word('refresh'),
                          onPressed: reload,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        const LanguageButton(),
                        IconButton(
                          tooltip: strings.signOut,
                          icon: const Icon(Icons.logout),
                          onPressed: () =>
                              ref.read(authControllerProvider.notifier).logout(),
                        ),
                      ],
                    ),
                    if (user.roles.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (final role in user.roles)
                            Chip(
                              label: Text(role),
                              backgroundColor: AppColors.onHeader,
                              side: BorderSide.none,
                              labelStyle: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.midnight,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const OutboxBanner(),
                      if (quick.isNotEmpty) ...[
                        SectionHeader(strings.word('quick_actions')),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final module in quick)
                              ActionChip(
                                key: Key('quick-${module.id}'),
                                backgroundColor: colors
                                    .of(module.area)
                                    .withValues(alpha: 0.14),
                                side: BorderSide.none,
                                avatar: Icon(
                                  Icons.add,
                                  color: colors.of(module.area),
                                ),
                                label: Text(strings.moduleTitle(module.id)),
                                onPressed: () =>
                                    _quick(context, ref, module.id),
                              ),
                          ],
                        ),
                      ],
                      dashboard.when(
                        data: (data) => Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: DashboardView(
                            data: data,
                            part: DashboardPart.summary,
                          ),
                        ),
                        loading: () => const Padding(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (_, _) => Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: AppCard(
                            onTap: reload,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(strings.word('dashboard_failed')),
                                ),
                                Icon(
                                  Icons.refresh,
                                  color: theme.colorScheme.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SectionHeader(strings.word('modules')),
                      if (sections.isEmpty)
                        SizedBox(
                          height: AppSizes.emptyAreaHeight,
                          child: EmptyView(message: strings.noAccess),
                        )
                      else
                        _sectionGrid(context, user, sections, colors),
                      if (dashboard.value case final data?)
                        DashboardView(data: data, part: DashboardPart.details),
                      // Room for the floating bar.
                      const SizedBox(height: AppSizes.navHeight),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionGrid(
    BuildContext context,
    AuthUser user,
    List<HomeSection> sections,
    DomainColors colors,
  ) {
    final strings = AppStrings.of(context);

    return AppCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          const columns = 4;
          final cell = constraints.maxWidth / columns;
          return Wrap(
            children: [
              for (final section in sections)
                SizedBox(
                  width: cell,
                  child: _SectionCell(
                    key: Key('section-${section.id}'),
                    icon: section.icon,
                    color: colors.of(section.area),
                    title: section.title(strings),
                    onTap: () => openHomeSection(context, user, section),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A module entry: a round icon over its name.
class _SectionCell extends StatelessWidget {
  const _SectionCell({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.xs,
        ),
        child: Column(
          children: [
            Container(
              width: AppSizes.cellCircle,
              height: AppSizes.cellCircle,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}
