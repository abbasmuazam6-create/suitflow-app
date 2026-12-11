/// Spacing, radii and sizes. Screens use these names, never raw numbers.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class AppRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 40;
}

abstract final class AppSizes {
  /// The scanner's aiming frame.
  static const double scanFrameWidth = 280;
  static const double scanFrameHeight = 160;
  static const double scanFrameBorder = 4;
  static const double scanTick = 56;

  /// Minimum height of buttons and inputs: large enough for a thumb.
  static const double touchTarget = 52;

  /// Buttons are compact: smaller than a field, still easy to tap.
  static const double buttonHeight = 44;
  static const double buttonMinWidth = 96;
  static const double fieldPadding = 12;
  static const double iconBadge = 44;
  static const double spinner = 22;
  static const double stateIcon = 56;
  static const double brandLogo = 36;
  static const double profileLogo = 96;
  static const double homeLogo = 56;
  static const double statIcon = 20;
  static const double emptyAreaHeight = 240;

  /// Dashboard: the tape chart, its ruler ticks and the thin area stripe on
  /// list tiles.
  static const double chartHeight = 112;
  static const double tickHeight = 6;
  static const double tickGap = 8;
  static const double barMinHeight = 3;
  static const double splitBarHeight = 12;
  static const double rankBarHeight = 6;
  static const double stripeWidth = 4;
  static const double statBadge = 34;
  static const double loginLogo = 112;
  static const double loginHeaderHeight = 330;
  static const double loginDecorLarge = 240;
  static const double loginDecorSmall = 130;
  static const double loginRise = 40;
  static const double shakeReach = 10;
  static const double filterBarHeight = 48;
  static const double cellCircle = 56;
  static const double navHeight = 68;
  static const double navCircle = 52;
  static const double headerIcon = 44;

  /// Content stops growing on tablets and landscape phones.
  static const double contentMaxWidth = 560;
}
