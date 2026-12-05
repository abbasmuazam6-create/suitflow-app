import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// A name and a figure with a thin bar showing its share of the largest one.
class RankRow extends StatelessWidget {
  const RankRow({
    super.key,
    required this.title,
    required this.value,
    required this.share,
    required this.color,
    this.caption,
  });

  final String title;
  final String value;

  /// 0 to 1, relative to the biggest row of the list.
  final double share;
  final Color color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(value, style: theme.textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.sm),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: AppSizes.rankBarHeight,
              color: color,
              backgroundColor: color.withValues(alpha: 0.14),
            ),
          ),
          if (caption != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                caption!,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
  }
}
