import 'package:chat/shared/theme/app_tokens.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color primary = Color(0xFF0B5FFF);
  static const Color secondary = Color(0xFF00A99D);
  static const Color success = Color(0xFF1E9E5A);
  static const Color warning = Color(0xFFE08A00);
  static const Color error = Color(0xFFD93036);

  static ThemeData lightTheme = _theme(_lightScheme);
  static ThemeData darkTheme = _theme(_darkScheme);

  static final ColorScheme _lightScheme = const ColorScheme(
    brightness: Brightness.light,
    primary: primary,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD9E5FF),
    onPrimaryContainer: Color(0xFF001B4D),
    secondary: secondary,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFB6F0EA),
    onSecondaryContainer: Color(0xFF002D29),
    tertiary: Color(0xFF5C5D8A),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFE2E0FF),
    onTertiaryContainer: Color(0xFF181A3A),
    error: error,
    onError: Colors.white,
    errorContainer: Color(0xFFFFDAD9),
    onErrorContainer: Color(0xFF410003),
    surface: Color(0xFFF6F8FC),
    onSurface: Color(0xFF141B2D),
    onSurfaceVariant: Color(0xFF4D5871),
    outline: Color(0xFF78829B),
    outlineVariant: Color(0xFFD6DCE8),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF2B3140),
    onInverseSurface: Color(0xFFF2F5FC),
    inversePrimary: Color(0xFFABC4FF),
    surfaceTint: primary,
  );

  static final ColorScheme _darkScheme = const ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFABC4FF),
    onPrimary: Color(0xFF002B78),
    primaryContainer: Color(0xFF003EA9),
    onPrimaryContainer: Color(0xFFD9E5FF),
    secondary: Color(0xFF80D8CF),
    onSecondary: Color(0xFF003732),
    secondaryContainer: Color(0xFF00504A),
    onSecondaryContainer: Color(0xFFB6F0EA),
    tertiary: Color(0xFFC2C2F5),
    onTertiary: Color(0xFF2D2F57),
    tertiaryContainer: Color(0xFF44456F),
    onTertiaryContainer: Color(0xFFE2E0FF),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690007),
    errorContainer: Color(0xFF93000D),
    onErrorContainer: Color(0xFFFFDAD9),
    surface: Color(0xFF0D1220),
    onSurface: Color(0xFFE3E9F7),
    onSurfaceVariant: Color(0xFFB9C3D9),
    outline: Color(0xFF9099B0),
    outlineVariant: Color(0xFF444C62),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE3E9F7),
    onInverseSurface: Color(0xFF1A2131),
    inversePrimary: Color(0xFF0B5FFF),
    surfaceTint: Color(0xFFABC4FF),
  );

  static ThemeData _theme(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
    );
    final textTheme = GoogleFonts.manropeTextTheme(base.textTheme);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme.copyWith(
        displayLarge: textTheme.displayLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        displayMedium: textTheme.displayMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        displaySmall: textTheme.displaySmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        titleSmall: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: textTheme.bodyLarge?.copyWith(height: 1.34),
        bodyMedium: textTheme.bodyMedium?.copyWith(height: 1.32),
        labelLarge: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: scheme.surface.withValues(alpha: 0.95),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: AppElevation.low,
        color: scheme.brightness == Brightness.light
            ? Colors.white
            : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lg),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(56, 52),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(56, 52),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.md,
          borderSide: BorderSide(color: scheme.error, width: 1.4),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.sm),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: scheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
