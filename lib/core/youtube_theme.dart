import 'package:flutter/material.dart';

/// Exact color tokens matching the Official YouTube Android app (dark & light).
abstract final class YtColors {
  // Brand accents
  static const red = Color(0xFFFF0000);
  static const liveRed = Color(0xFFE1002D);
  static const blueDark = Color(0xFF3EA6FF);
  static const blueTrackDark = Color(0xFF1C4E7A);
  static const blueLight = Color(0xFF065FD4);
  static const blueTrackLight = Color(0xFFA8C7FA);

  // Dark surfaces (exact YouTube Android dark mode)
  static const darkBg = Color(0xFF0F0F0F);
  static const oledBg = Color(0xFF000000);
  static const darkSurfaceLow = Color(0xFF181818);
  static const darkSurface = Color(0xFF212121);
  static const darkChip = Color(0xFF272727);
  static const darkMenu = Color(0xFF282828);
  static const darkElevated = Color(0xFF383838);
  static const darkDivider = Color(0xFF272727);
  static const darkTextPrimary = Color(0xFFF1F1F1);
  static const darkTextSecondary = Color(0xFFAAAAAA);
  static const darkSwitchThumbOff = Color(0xFFCCCCCC);
  static const darkSwitchTrackOff = Color(0xFF4D4D4D);
  static const darkAccountPill = Color(0xFF222436);
  static const darkTintedPill = Color(0xFFD6DCFA);

  // Light surfaces (exact YouTube Android light mode)
  static const lightBg = Color(0xFFFFFFFF);
  static const lightSurfaceLow = Color(0xFFF8F8F8);
  static const lightSurface = Color(0xFFF2F2F2);
  static const lightChip = Color(0xFFF2F2F2);
  static const lightMenu = Color(0xFFFFFFFF);
  static const lightElevated = Color(0xFFE5E5E5);
  static const lightDivider = Color(0xFFE5E5E5);
  static const lightTextPrimary = Color(0xFF0F0F0F);
  static const lightTextSecondary = Color(0xFF606060);
  static const lightSwitchThumbOff = Color(0xFFFFFFFF);
  static const lightSwitchTrackOff = Color(0xFFC4C4C4);
  static const lightAccountPill = Color(0xFFE8ECFA);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) => Theme.of(context).colorScheme.surface;

  static Color chipBg(BuildContext context) =>
      isDark(context) ? darkChip : lightChip;

  static Color chipSelectedBg(BuildContext context) =>
      isDark(context) ? darkTextPrimary : lightTextPrimary;

  static Color chipSelectedFg(BuildContext context) =>
      isDark(context) ? darkBg : lightBg;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkTextPrimary : lightTextPrimary;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? darkTextSecondary : lightTextSecondary;

  static Color divider(BuildContext context) =>
      isDark(context) ? darkDivider : lightDivider;

  static Color menuBg(BuildContext context) =>
      isDark(context) ? darkMenu : lightMenu;

  static Color cardBg(BuildContext context) =>
      isDark(context) ? darkSurface : lightSurfaceLow;

  static Color blue(BuildContext context) =>
      isDark(context) ? blueDark : blueLight;
}

/// Official YouTube Android Material 3 [ThemeData] presets.
abstract final class YouTubeTheme {
  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: YtColors.blueDark,
    onPrimary: Color(0xFF0F0F0F),
    primaryContainer: YtColors.red,
    onPrimaryContainer: Colors.white,
    secondary: YtColors.blueDark,
    onSecondary: Color(0xFF0F0F0F),
    secondaryContainer: YtColors.darkChip,
    onSecondaryContainer: YtColors.darkTextPrimary,
    tertiary: YtColors.darkTintedPill,
    onTertiary: Color(0xFF0F0F0F),
    error: Color(0xFFFF4E45),
    onError: Colors.white,
    surface: YtColors.darkBg,
    onSurface: YtColors.darkTextPrimary,
    surfaceDim: YtColors.darkBg,
    surfaceBright: YtColors.darkElevated,
    surfaceContainerLowest: YtColors.darkBg,
    surfaceContainerLow: YtColors.darkSurfaceLow,
    surfaceContainer: YtColors.darkSurface,
    surfaceContainerHigh: YtColors.darkChip,
    surfaceContainerHighest: YtColors.darkElevated,
    onSurfaceVariant: YtColors.darkTextSecondary,
    outline: Color(0xFF3F3F3F),
    outlineVariant: YtColors.darkDivider,
    inverseSurface: YtColors.darkTextPrimary,
    onInverseSurface: YtColors.darkBg,
    inversePrimary: YtColors.red,
    surfaceTint: Colors.transparent,
  );

  static final _oledScheme = _darkScheme.copyWith(
    surface: YtColors.oledBg,
    surfaceDim: YtColors.oledBg,
    surfaceContainerLowest: YtColors.oledBg,
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: YtColors.blueLight,
    onPrimary: Colors.white,
    primaryContainer: YtColors.red,
    onPrimaryContainer: Colors.white,
    secondary: YtColors.blueLight,
    onSecondary: Colors.white,
    secondaryContainer: YtColors.lightChip,
    onSecondaryContainer: YtColors.lightTextPrimary,
    tertiary: YtColors.lightAccountPill,
    onTertiary: YtColors.lightTextPrimary,
    error: Color(0xFFCC0000),
    onError: Colors.white,
    surface: YtColors.lightBg,
    onSurface: YtColors.lightTextPrimary,
    surfaceDim: YtColors.lightSurfaceLow,
    surfaceBright: YtColors.lightBg,
    surfaceContainerLowest: YtColors.lightBg,
    surfaceContainerLow: YtColors.lightSurfaceLow,
    surfaceContainer: YtColors.lightSurface,
    surfaceContainerHigh: YtColors.lightChip,
    surfaceContainerHighest: YtColors.lightElevated,
    onSurfaceVariant: YtColors.lightTextSecondary,
    outline: Color(0xFFCCCCCC),
    outlineVariant: YtColors.lightDivider,
    inverseSurface: YtColors.lightTextPrimary,
    onInverseSurface: YtColors.lightBg,
    inversePrimary: YtColors.red,
    surfaceTint: Colors.transparent,
  );

  static TextTheme _ytTextTheme(TextTheme base, Color primary, Color secondary) {
    return base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: primary,
        letterSpacing: -0.4,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: primary,
        letterSpacing: -0.3,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: primary,
        letterSpacing: -0.2,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: primary,
        letterSpacing: -0.2,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: primary,
        height: 1.3,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: primary,
        height: 1.28,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: primary,
        height: 1.35,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: primary,
        height: 1.35,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: secondary,
        height: 1.32,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: primary,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: secondary,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: secondary,
      ),
    );
  }

  static SwitchThemeData _switchTheme({required bool isDark}) {
    return SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return isDark ? YtColors.blueDark : YtColors.blueLight;
        }
        return isDark
            ? YtColors.darkSwitchThumbOff
            : YtColors.lightSwitchThumbOff;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return isDark ? YtColors.blueTrackDark : YtColors.blueTrackLight;
        }
        return isDark
            ? YtColors.darkSwitchTrackOff
            : YtColors.lightSwitchTrackOff;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackOutlineWidth: const WidgetStatePropertyAll(0),
    );
  }

  static ThemeData get darkTheme => _buildTheme(_darkScheme, isDark: true);

  static ThemeData get oledTheme => _buildTheme(_oledScheme, isDark: true);

  static ThemeData get lightTheme => _buildTheme(_lightScheme, isDark: false);

  static ThemeData dynamicTheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return _buildTheme(
      isDark
          ? _darkScheme.copyWith(primary: scheme.primary)
          : _lightScheme.copyWith(primary: scheme.primary),
      isDark: isDark,
    );
  }

  static ThemeData _buildTheme(ColorScheme scheme, {required bool isDark}) {
    final base = isDark ? ThemeData.dark() : ThemeData.light();
    final primaryText =
        isDark ? YtColors.darkTextPrimary : YtColors.lightTextPrimary;
    final secondaryText =
        isDark ? YtColors.darkTextSecondary : YtColors.lightTextSecondary;

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      cardColor: isDark ? YtColors.darkSurface : YtColors.lightSurfaceLow,
      dividerColor: isDark ? YtColors.darkDivider : YtColors.lightDivider,
      dividerTheme: DividerThemeData(
        color: isDark ? YtColors.darkDivider : YtColors.lightDivider,
        thickness: 0.7,
        space: 1,
      ),
      textTheme: _ytTextTheme(base.textTheme, primaryText, secondaryText),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: primaryText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 8,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: primaryText,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: primaryText, size: 24),
        actionsIconTheme: IconThemeData(color: primaryText, size: 24),
      ),
      switchTheme: _switchTheme(isDark: isDark),
      iconTheme: IconThemeData(color: primaryText, size: 22),
      tabBarTheme: TabBarThemeData(
        indicatorColor: primaryText,
        labelColor: primaryText,
        unselectedLabelColor: secondaryText,
        dividerColor: isDark ? YtColors.darkDivider : YtColors.lightDivider,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? YtColors.darkMenu : YtColors.lightMenu,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? YtColors.darkSurface : YtColors.lightBg,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF323232) : const Color(0xFF212121),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13.5),
        actionTextColor: YtColors.blueDark,
      ),
    );
  }
}
