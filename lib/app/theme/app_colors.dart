import 'package:flutter/material.dart';

/// Brand colours. Everything else is derived from these or from the scheme.
abstract final class AppColors {
  /// Brand seed colour; Material 3 derives the full palette from it.
  static const seed = Color(0xFF1F3A5F);

  /// Dark surfaces follow the client's navy sketches.
  static const darkSurface = Color(0xFF0E1620);
  static const darkSurfaceContainer = Color(0xFF152130);
}

/// The business areas, named as roles: blue for trading, orange for
/// manufacturing, teal for stock and accounts.
enum DomainRole { trading, manufacturing, stockAndAccounts }

@immutable
class DomainColors extends ThemeExtension<DomainColors> {
  const DomainColors({
    required this.trading,
    required this.manufacturing,
    required this.stockAndAccounts,
  });

  static const light = DomainColors(
    trading: Color(0xFF1E6FD9),
    manufacturing: Color(0xFFC25E00),
    stockAndAccounts: Color(0xFF0B7A6C),
  );

  static const dark = DomainColors(
    trading: Color(0xFF6FA6FF),
    manufacturing: Color(0xFFFFA24D),
    stockAndAccounts: Color(0xFF3CC9B8),
  );

  final Color trading;
  final Color manufacturing;
  final Color stockAndAccounts;

  Color of(DomainRole role) => switch (role) {
        DomainRole.trading => trading,
        DomainRole.manufacturing => manufacturing,
        DomainRole.stockAndAccounts => stockAndAccounts,
      };

  @override
  DomainColors copyWith({
    Color? trading,
    Color? manufacturing,
    Color? stockAndAccounts,
  }) {
    return DomainColors(
      trading: trading ?? this.trading,
      manufacturing: manufacturing ?? this.manufacturing,
      stockAndAccounts: stockAndAccounts ?? this.stockAndAccounts,
    );
  }

  @override
  DomainColors lerp(ThemeExtension<DomainColors>? other, double t) {
    if (other is! DomainColors) return this;
    return DomainColors(
      trading: Color.lerp(trading, other.trading, t)!,
      manufacturing: Color.lerp(manufacturing, other.manufacturing, t)!,
      stockAndAccounts:
          Color.lerp(stockAndAccounts, other.stockAndAccounts, t)!,
    );
  }
}

extension DomainColorsContext on BuildContext {
  DomainColors get domainColors =>
      Theme.of(this).extension<DomainColors>() ?? DomainColors.light;
}
