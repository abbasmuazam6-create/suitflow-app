import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_card.dart';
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
import '../data/dashboard_provider.dart';
import '../domain/home_sections.dart';
import 'dashboard_view.dart';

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

    Future<void> refresh() async {
      ref.invalidate(dashboardProvider);
      try {
        await ref.read(dashboardProvider.future);
      } catch (_) {
        // The error is shown on the page itself.
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.appName),
        actions: [
          RefreshButton(
            tooltip: strings.word('refresh'),
            onPressed: () => ref.invalidate(dashboardProvider),
          ),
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
            child: RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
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
                  if (quick.isNotEmpty) ...[
                    SectionHeader(strings.word('quick_actions')),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final module in quick)
                          ActionChip(
                            key: Key('quick-${module.id}'),
                            avatar: Icon(
                              Icons.add,
                              color: colors.of(module.area),
                            ),
                            label: Text(strings.moduleTitle(module.id)),
                            onPressed: () => _quick(context, ref, module.id),
                          ),
                      ],
                    ),
                  ],
                  dashboard.when(
                    data: (data) => DashboardView(data: data),
                    loading: () => const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, _) => Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: AppCard(
                        onTap: () => ref.invalidate(dashboardProvider),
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
                ],
              ),
            ),
          ),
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
    final rows = <Widget>[];
    for (var i = 0; i < sections.length; i += 2) {
      Widget tile(HomeSection section) => _SectionTile(
            key: Key('section-${section.id}'),
            icon: section.icon,
            color: colors.of(section.area),
            title: section.title(strings),
            onTap: () => _open(context, user, section),
          );
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tile(sections[i])),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: i + 1 < sections.length
                    ? tile(sections[i + 1])
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      rows.add(const SizedBox(height: AppSpacing.sm));
    }
    return Column(children: rows);
  }
}

/// A module entry: a tinted badge over its name, with the business-area
/// colour as a stripe on the leading edge.
class _SectionTile extends StatelessWidget {
  const _SectionTile({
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

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: AppSizes.stripeWidth,
            height: AppSizes.iconBadge,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Icon(icon, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
