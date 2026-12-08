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
    this.large = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// A secondary action, drawn as an outline.
  final bool quiet;

  /// The main button of a screen: full width and taller than the others.
  final bool large;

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

    final style = large
        ? ButtonStyle(
            minimumSize: WidgetStatePropertyAll(
              Size.fromHeight(AppSizes.touchTarget),
            ),
          )
        : null;

    return quiet
        ? OutlinedButton(style: style, onPressed: action, child: child)
        : FilledButton(style: style, onPressed: action, child: child);
  }
}
