import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Two amounts side by side as one bar, with a legend underneath.
class SplitBar extends StatelessWidget {
  const SplitBar({
    super.key,
    required this.firstLabel,
    required this.firstValue,
    required this.firstColor,
    required this.secondLabel,
    required this.secondValue,
    required this.secondColor,
    required this.format,
  });

  final String firstLabel;
  final int firstValue;
  final Color firstColor;
  final String secondLabel;
  final int secondValue;
  final Color secondColor;
  final String Function(int value) format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = firstValue + secondValue;
    final firstFlex = total == 0 ? 1 : firstValue;
    final secondFlex = total == 0 ? 1 : secondValue;

    Widget legend(String label, int value, Color color) => Expanded(
          child: Row(
            children: [
              Container(
                width: AppSizes.splitBarHeight,
                height: AppSizes.splitBarHeight,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppRadii.sm / 2),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '$label  ${format(value)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        );

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          child: SizedBox(
            height: AppSizes.splitBarHeight,
            child: Row(
              children: [
                if (firstFlex > 0)
                  Expanded(flex: firstFlex, child: ColoredBox(color: firstColor)),
                if (secondFlex > 0)
                  Expanded(
                    flex: secondFlex,
                    child: ColoredBox(color: secondColor),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            legend(firstLabel, firstValue, firstColor),
            legend(secondLabel, secondValue, secondColor),
          ],
        ),
      ],
    );
  }
}
