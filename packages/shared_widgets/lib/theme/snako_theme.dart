import 'package:flutter/material.dart';

abstract final class SnakoColors {
  static const Color harissa = Color(0xFFD9341C);
  static const Color harissaText = Color(0xFFCE321C);
  static const Color semoule = Color(0xFFFFC83D);
  static const Color cafeNoir = Color(0xFF1E1A1D);
  static const Color creme = Color(0xFFFFF4E3);
  static const Color mintTea = Color(0xFF2EC4A0);
}

abstract final class SnakoTheme {
  // SnakoCurrency draws the dinar symbol (Formatters.dinarSymbol) in any text.
  static const List<String> _fontFallback = [
    'NotoNaskhArabic',
    'packages/shared_widgets/SnakoCurrency',
  ];

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: SnakoColors.harissa,
      brightness: Brightness.light,
    ).copyWith(
      primary: SnakoColors.harissaText,
      onPrimary: Colors.white,
      secondary: SnakoColors.semoule,
      onSecondary: SnakoColors.cafeNoir,
      tertiary: SnakoColors.mintTea,
      onTertiary: SnakoColors.cafeNoir,
      error: SnakoColors.harissaText,
      onError: Colors.white,
      surface: SnakoColors.creme,
      onSurface: SnakoColors.cafeNoir,
      surfaceDim: SnakoColors.creme,
      surfaceBright: SnakoColors.creme,
      surfaceContainerLowest: SnakoColors.creme,
      surfaceContainerLow: SnakoColors.creme,
      surfaceContainer: SnakoColors.creme,
      surfaceContainerHigh: SnakoColors.creme,
      surfaceContainerHighest: SnakoColors.creme,
      outline: SnakoColors.cafeNoir.withValues(alpha: 0.24),
      outlineVariant: SnakoColors.cafeNoir.withValues(alpha: 0.12),
      inverseSurface: SnakoColors.cafeNoir,
      onInverseSurface: SnakoColors.creme,
      surfaceTint: Colors.transparent,
    );

    return _theme(colorScheme);
  }

  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: SnakoColors.harissa,
      brightness: Brightness.dark,
    ).copyWith(
      primary: SnakoColors.semoule,
      onPrimary: SnakoColors.cafeNoir,
      secondary: SnakoColors.semoule,
      onSecondary: SnakoColors.cafeNoir,
      tertiary: SnakoColors.mintTea,
      onTertiary: SnakoColors.cafeNoir,
      error: SnakoColors.semoule,
      onError: SnakoColors.cafeNoir,
      surface: SnakoColors.cafeNoir,
      onSurface: SnakoColors.creme,
      surfaceDim: SnakoColors.cafeNoir,
      surfaceBright: SnakoColors.cafeNoir,
      surfaceContainerLowest: SnakoColors.cafeNoir,
      surfaceContainerLow: SnakoColors.cafeNoir,
      surfaceContainer: SnakoColors.cafeNoir,
      surfaceContainerHigh: SnakoColors.cafeNoir,
      surfaceContainerHighest: SnakoColors.cafeNoir,
      outline: SnakoColors.creme.withValues(alpha: 0.24),
      outlineVariant: SnakoColors.creme.withValues(alpha: 0.12),
      inverseSurface: SnakoColors.creme,
      onInverseSurface: SnakoColors.cafeNoir,
      surfaceTint: Colors.transparent,
    );

    return _theme(colorScheme);
  }

  static ThemeData _theme(ColorScheme colorScheme) {
    final textColor = colorScheme.onSurface;
    final textTheme = ThemeData(brightness: colorScheme.brightness).textTheme
        .apply(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fontFallback,
          bodyColor: textColor,
          displayColor: textColor,
        )
        .copyWith(
          displayLarge: TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: _fontFallback,
            fontSize: 57,
            height: 1.12,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          displayMedium: TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: _fontFallback,
            fontSize: 45,
            height: 1.15,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          displaySmall: TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: _fontFallback,
            fontSize: 36,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          headlineLarge: TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: _fontFallback,
            fontSize: 40,
            height: 1.1,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          headlineMedium: TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: _fontFallback,
            fontSize: 32,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          headlineSmall: TextStyle(
            fontFamily: 'Fraunces',
            fontFamilyFallback: _fontFallback,
            fontSize: 28,
            height: 1.25,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          titleLarge: TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
          bodyLarge: TextStyle(
            fontSize: 16,
            height: 1.625,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            height: 1.5,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
          labelSmall: TextStyle(
            fontSize: 13,
            height: 18 / 13,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      primaryColor: colorScheme.primary,
      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
      fontFamily: 'Cairo',
      fontFamilyFallback: _fontFallback,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SnakoColors.harissa,
          foregroundColor: Colors.white,
          disabledBackgroundColor: colorScheme.onSurface.withValues(
            alpha: 0.12,
          ),
          disabledForegroundColor: colorScheme.onSurface.withValues(
            alpha: 0.38,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SnakoColors.harissa,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: colorScheme.primary),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          side: BorderSide(color: colorScheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: SnakoColors.harissa,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: colorScheme.onSurfaceVariant,
        backgroundColor: colorScheme.surface,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.secondaryContainer,
        selectedIconTheme: IconThemeData(color: colorScheme.primary),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fontFallback,
          color: colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fontFallback,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        constraints: BoxConstraints(maxWidth: 640),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerColor: colorScheme.outlineVariant,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontFamilyFallback: _fontFallback,
          color: colorScheme.onInverseSurface,
        ),
      ),
    );
  }
}
