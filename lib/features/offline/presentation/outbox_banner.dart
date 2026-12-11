import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_card.dart';
import '../../modules/domain/module_strings.dart';
import '../data/outbox_controller.dart';
import 'outbox_screen.dart';

/// A strip on Home when records wait for signal or were refused. Nothing shows
/// when the queue is empty.
class OutboxBanner extends ConsumerWidget {
  const OutboxBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(outboxProvider).value ?? const [];
    final counts = outboxCounts(items);
    if (items.isEmpty) return const SizedBox.shrink();

    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final failed = counts.failed > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        key: const Key('outbox-banner'),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => const OutboxScreen()),
        ),
        child: Row(
          children: [
            Icon(
              failed ? Icons.error : Icons.cloud_upload_outlined,
              color: failed ? theme.colorScheme.error : AppColors.amber,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                [
                  if (counts.waiting > 0)
                    '${counts.waiting} ${strings.word('waiting_upload')}',
                  if (counts.failed > 0)
                    '${counts.failed} ${strings.word('failed')}',
                ].join('  |  '),
                key: const Key('outbox-summary'),
                style: theme.textTheme.titleSmall,
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
