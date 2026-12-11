import 'package:flutter/material.dart';

/// Brand colours. Everything else is derived from these or from the scheme.
abstract final class AppColors {
  /// Brand seed colour; Material 3 derives the full palette from it.
  static const seed = Color(0xFF2A1A52);

  /// Buttons and highlights: a deep rose in light mode, a softer one in dark.
  static const primaryLight = Color(0xFFB83A6B);
  static const primaryDark = Color(0xFFFF8FB5);

  /// Dark surfaces follow the client's navy sketches.
  static const darkSurface = Color(0xFF0E1620);
  static const darkSurfaceContainer = Color(0xFF152130);

  /// Light mode is a soft grey canvas with white cards on it.
  static const lightCanvas = Color(0xFFF5F5F8);
  static const lightCard = Color(0xFFFFFFFF);

  /// The dark header band shown at the top of every screen.
  static const midnight = Color(0xFF0A1330);
  static const midnightEnd = Color(0xFF2A1A52);
  static const onHeader = Color(0xFFFFFFFF);
  static const onHeaderMuted = Color(0xB3FFFFFF);
  static const onHeaderFaint = Color(0x24FFFFFF);

  /// Bright accents for charts, badges and the floating bar.
  static const amber = Color(0xFFFFB400);

  /// A scan or save that worked.
  static const success = Color(0xFF2E9E5B);
  static const coral = Color(0xFFF2766B);
  static const ember = Color(0xFFFF8A3D);
  static const rose = Color(0xFFD64C7F);
  static const mint = Color(0xFFBFEBDD);
  static const mintDeep = Color(0xFF3FA7B8);
  static const darkNav = Color(0xFF1B2B3C);

  /// A light wash of the bar's mint, for chips and quiet buttons.
  static const mintSoft = Color(0x66BFEBDD);
  static const navSelected = Color(0xFF0A1330);

  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [midnight, midnightEnd],
  );
  static const warmGradient = LinearGradient(colors: [amber, coral]);
  static const coolGradient = LinearGradient(colors: [mint, mintDeep]);
  static const brandGradient = LinearGradient(colors: [ember, rose]);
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
