import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/business_repository.dart';

/// The business's logo in a round frame; the first letter of its name when it
/// has no logo.
class BusinessLogo extends ConsumerWidget {
  const BusinessLogo({super.key, this.size = AppSizes.brandLogo});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      authControllerProvider.select((state) => state.value?.profile),
    );
    final bytes = ref.watch(businessLogoProvider).value;
    final theme = Theme.of(context);
    final name = profile?.name.trim() ?? '';

    return Container(
      key: const Key('business-logo'),
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.onHeader,
      ),
      alignment: Alignment.center,
      child: bytes != null
          ? Image.memory(bytes, fit: BoxFit.cover, width: size, height: size)
          : Text(
              name.isEmpty ? '' : name.characters.first.toUpperCase(),
              style: theme.textTheme.titleMedium?.copyWith(
                color: AppColors.midnight,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}

/// The app bar of every page: the business logo and name beside the page
/// title, so people always see whose books they are in.
class BrandedAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const BrandedAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.bottom,
  });

  final String title;
  final Widget? leading;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize => Size.fromHeight(
        kToolbarHeight + AppSpacing.md + (bottom?.preferredSize.height ?? 0),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(
      authControllerProvider.select((state) => state.value?.profile?.name),
    );
    final theme = Theme.of(context);
    final bar = theme.appBarTheme;
    final muted = bar.foregroundColor?.withValues(alpha: 0.7);

    return AppBar(
      toolbarHeight: kToolbarHeight + AppSpacing.md,
      leading: leading,
      actions: actions,
      bottom: bottom,
      titleSpacing: leading == null && !Navigator.of(context).canPop() ? AppSpacing.md : 0,
      title: Row(
        children: [
          if (business != null) ...[
            const BusinessLogo(),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (business != null)
                  Text(
                    business,
                    key: const Key('brand-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(color: muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
