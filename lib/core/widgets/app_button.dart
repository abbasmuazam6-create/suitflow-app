import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// The one button. Shows a spinner while [busy] and ignores taps meanwhile.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.quiet = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// A secondary action, drawn as an outline.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(
            width: AppSizes.spinner,
            height: AppSizes.spinner,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label);
    final action = busy ? null : onPressed;

    return quiet
        ? OutlinedButton(onPressed: action, child: child)
        : FilledButton(onPressed: action, child: child);
  }
}
