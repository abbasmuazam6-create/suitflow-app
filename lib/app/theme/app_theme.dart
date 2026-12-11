import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  /// The Nastaliq face for Urdu text. Its letters are tall and slanted, so the
  /// line height is raised to stop the marks being clipped.
  static const urduFont = 'NotoNastaliqUrdu';

  static ThemeData forUrdu(ThemeData theme) {
    return theme.copyWith(
      textTheme: theme.textTheme.apply(
        fontFamily: urduFont,
        heightFactor: 1.5,
      ),
      primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: urduFont),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    var scheme = ColorScheme.fromSeed(
      seedColor: AppColors.seed,
      brightness: brightness,
    );
    scheme = isDark
        ? scheme.copyWith(
            primary: AppColors.primaryDark,
            onPrimary: AppColors.midnight,
            surface: AppColors.darkSurface,
            surfaceContainer: AppColors.darkSurfaceContainer,
            surfaceContainerLow: AppColors.darkSurfaceContainer,
          )
        : scheme.copyWith(
            primary: AppColors.primaryLight,
            onPrimary: AppColors.onHeader,
            surface: AppColors.lightCanvas,
            surfaceContainer: AppColors.lightCard,
            surfaceContainerLow: AppColors.lightCard,
          );

    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme;
    const buttonSize = Size(AppSizes.buttonMinWidth, AppSizes.buttonHeight);
    const buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.lg);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      extensions: [isDark ? DomainColors.dark : DomainColors.light],
      textTheme: text.copyWith(
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: isDark ? scheme.surface : AppColors.midnight,
        foregroundColor: isDark ? scheme.onSurface : AppColors.onHeader,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: isDark ? scheme.onSurface : AppColors.onHeader,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 0 : 1.5,
        shadowColor: AppColors.midnight.withValues(alpha: 0.12),
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
          side: isDark
              ? BorderSide(color: scheme.outlineVariant)
              : BorderSide.none,
        ),
      ),
      // Chips and quiet buttons wear the floating bar's colours: mint on
      // light, the bar's navy on dark, midnight ink, pill shaped.
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: isDark ? AppColors.darkNav : AppColors.mintSoft,
        selectedColor: isDark ? AppColors.midnightEnd : AppColors.mint,
        labelStyle: text.labelLarge?.copyWith(
          color: isDark ? scheme.onSurface : AppColors.midnight,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSizes.fieldPadding,
        ),
        fillColor: isDark ? null : AppColors.lightCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          textStyle: text.labelLarge,
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          padding: buttonPadding,
          textStyle: text.labelLarge,
          shape: const StadiumBorder(),
          side: BorderSide.none,
          backgroundColor: isDark ? AppColors.darkNav : AppColors.mintSoft,
          foregroundColor: isDark ? scheme.onSurface : AppColors.midnight,
        ),
      ),
    );
  }

  /// Content that sits on the dark header band (greeting, icon buttons, role
  /// chips) is drawn in white.
  static ThemeData onHeader(ThemeData theme) {
    return theme.copyWith(
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.onHeader,
          backgroundColor: AppColors.onHeaderFaint,
          minimumSize: const Size.square(AppSizes.headerIcon),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.onHeader),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        backgroundColor: AppColors.onHeaderFaint,
        side: BorderSide.none,
        labelStyle: theme.textTheme.labelMedium?.copyWith(
          color: AppColors.onHeader,
        ),
      ),
    );
  }
}
