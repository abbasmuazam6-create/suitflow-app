import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/state_views.dart';
import '../../business/presentation/business_logo.dart';
import '../../modules/domain/module_strings.dart';
import '../data/outbox_controller.dart';
import '../domain/outbox_item.dart';

/// Records saved on the phone: those waiting for signal, and those the server
/// refused (shown as failed, with its reason, and deletable).
class OutboxScreen extends ConsumerWidget {
  const OutboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final items = ref.watch(outboxProvider).value ?? const <OutboxItem>[];
    final counts = outboxCounts(items);

    return Scaffold(
      appBar: BrandedAppBar(
        title: strings.word('outbox'),
        actions: [
          IconButton(
            key: const Key('outbox-upload'),
            tooltip: strings.word('upload_now'),
            icon: const Icon(Icons.cloud_upload_outlined),
            onPressed: counts.waiting == 0
                ? null
                : () => ref.read(outboxProvider.notifier).flush(),
          ),
        ],
      ),
      body: items.isEmpty
          ? EmptyView(message: strings.word('outbox_empty'))
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final item in items) ...[
                  AppCard(
                    key: Key('outbox-${item.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              item.state == OutboxState.failed
                                  ? Icons.error
                                  : Icons.schedule,
                              color: item.state == OutboxState.failed
                                  ? theme.colorScheme.error
                                  : AppColors.amber,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                item.label,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            Text(
                              strings.word(
                                item.state == OutboxState.failed
                                    ? 'failed'
                                    : 'waiting_upload',
                              ),
                              key: Key('outbox-state-${item.id}'),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: item.state == OutboxState.failed
                                    ? theme.colorScheme.error
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        if (item.state == OutboxState.failed) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            item.error ?? '',
                            key: Key('outbox-error-${item.id}'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                          Text(
                            strings.word('failed_hint'),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            if (item.state == OutboxState.failed)
                              AppButton(
                                key: Key('outbox-retry-${item.id}'),
                                label: strings.word('try_again_item'),
                                quiet: true,
                                onPressed: () => ref
                                    .read(outboxProvider.notifier)
                                    .retry(item.id),
                              ),
                            AppButton(
                              key: Key('outbox-delete-${item.id}'),
                              label: strings.word('delete'),
                              quiet: true,
                              onPressed: () => ref
                                  .read(outboxProvider.notifier)
                                  .delete(item.id),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
    );
  }
}
