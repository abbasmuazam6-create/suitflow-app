import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/state_views.dart';
import 'auth_controller.dart';

/// Shown while the saved session is checked, and when it cannot be checked
/// (no signal) with a retry.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: auth.hasError && !auth.isLoading
            ? ErrorView(
                message: auth.error is ApiException
                    ? (auth.error! as ApiException).message
                    : strings.genericError,
                retryLabel: strings.retry,
                onRetry: () => ref.invalidate(authControllerProvider),
              )
            : LoadingView(label: strings.loading),
      ),
    );
  }
}
