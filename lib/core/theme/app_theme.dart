import 'package:flutter/material.dart';

import 'design_tokens.dart';

export 'app_icons.dart';
export 'design_tokens.dart';

/// LifeOS Theme System — Material 3 refined for a calm, Linear/Raycast-caliber
/// personal productivity operating system.
final class LifeOsTheme {
  LifeOsTheme._();

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: LifeOsTokens.primary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF1E2144),
      onPrimaryContainer: Color(0xFFC5C7FF),
      secondary: LifeOsTokens.secondary,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFF261F42),
      onSecondaryContainer: Color(0xFFD5C8FF),
      tertiary: LifeOsTokens.highlightCyan,
      onTertiary: LifeOsTokens.bgPrimary,
      surface: LifeOsTokens.surface,
      onSurface: LifeOsTokens.textPrimary,
      onSurfaceVariant: LifeOsTokens.textSecondary,
      surfaceContainerLowest: LifeOsTokens.bgPrimary,
      surfaceContainerLow: LifeOsTokens.bgSecondary,
      surfaceContainer: LifeOsTokens.surface,
      surfaceContainerHigh: LifeOsTokens.surfaceElevated,
      surfaceContainerHighest: Color(0xFF1F232E),
      inverseSurface: LifeOsTokens.textPrimary,
      onInverseSurface: LifeOsTokens.bgPrimary,
      error: LifeOsTokens.error,
      onError: Colors.white,
      errorContainer: Color(0xFF3A1A22),
      onErrorContainer: LifeOsTokens.error,
      outline: LifeOsTokens.borderSoft,
      outlineVariant: LifeOsTokens.borderSubtle,
      shadow: Color(0x52000000),
      scrim: LifeOsTokens.overlayDim,
      surfaceTint: Colors.transparent,
    );

    const surfaces = LifeOsSurfaceColors(
      canvasBackground: LifeOsTokens.bgPrimary,
      sidebarBackground: LifeOsTokens.bgSecondary,
      cardBackground: LifeOsTokens.surface,
      cardElevated: LifeOsTokens.surfaceElevated,
      subtleBorder: LifeOsTokens.borderSubtle,
      softBorder: LifeOsTokens.borderSoft,
      textMuted: LifeOsTokens.textMuted,
      success: LifeOsTokens.success,
      warning: LifeOsTokens.warning,
      error: LifeOsTokens.error,
      accentPrimary: LifeOsTokens.primary,
      accentSecondary: LifeOsTokens.secondary,
      highlightCyan: LifeOsTokens.highlightCyan,
      glassFill: LifeOsTokens.surfaceGlass,
      glassBorder: LifeOsTokens.glassBorder,
    );

    return _buildTheme(colorScheme: colorScheme, surfaces: surfaces);
  }

  static ThemeData light() {
    const colorScheme = ColorScheme.light(
      brightness: Brightness.light,
      primary: LifeOsLightTokens.primary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE6E7FB),
      onPrimaryContainer: Color(0xFF282B8C),
      secondary: LifeOsLightTokens.secondary,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFECE6FB),
      onSecondaryContainer: Color(0xFF3E268A),
      tertiary: Color(0xFF0E8EAD),
      onTertiary: Colors.white,
      surface: LifeOsLightTokens.surface,
      onSurface: LifeOsLightTokens.textPrimary,
      onSurfaceVariant: LifeOsLightTokens.textSecondary,
      surfaceContainerLowest: LifeOsLightTokens.bgPrimary,
      surfaceContainerLow: LifeOsLightTokens.bgSecondary,
      surfaceContainer: LifeOsLightTokens.surface,
      surfaceContainerHigh: LifeOsLightTokens.surfaceElevated,
      surfaceContainerHighest: Color(0xFFE5E7EE),
      error: Color(0xFFD63B57),
      onError: Colors.white,
      errorContainer: Color(0xFFFFE4E9),
      onErrorContainer: Color(0xFF7D1529),
      outline: LifeOsLightTokens.borderSoft,
      outlineVariant: LifeOsLightTokens.borderSubtle,
      surfaceTint: Colors.transparent,
    );

    const surfaces = LifeOsSurfaceColors(
      canvasBackground: LifeOsLightTokens.bgPrimary,
      sidebarBackground: LifeOsLightTokens.bgSecondary,
      cardBackground: LifeOsLightTokens.surface,
      cardElevated: LifeOsLightTokens.surfaceElevated,
      subtleBorder: LifeOsLightTokens.borderSubtle,
      softBorder: LifeOsLightTokens.borderSoft,
      textMuted: LifeOsLightTokens.textMuted,
      success: Color(0xFF169766),
      warning: Color(0xFFC27C0A),
      error: Color(0xFFD63B57),
      accentPrimary: LifeOsLightTokens.primary,
      accentSecondary: LifeOsLightTokens.secondary,
      highlightCyan: Color(0xFF0E8EAD),
      glassFill: Color(0xD9FFFFFF),
      glassBorder: Color(0x1F0F172A),
    );

    return _buildTheme(colorScheme: colorScheme, surfaces: surfaces);
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required LifeOsSurfaceColors surfaces,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    final textPrimary = colorScheme.onSurface;
    final textSecondary = colorScheme.onSurfaceVariant;
    final base = ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      visualDensity: VisualDensity.standard,
    );

    final textTheme = TextTheme(
      displayLarge: LifeOsTokens.displayLarge(color: textPrimary),
      displayMedium: LifeOsTokens.display(color: textPrimary, size: 24),
      displaySmall: LifeOsTokens.display(color: textPrimary),
      headlineLarge: LifeOsTokens.display(color: textPrimary, size: 24),
      headlineMedium: LifeOsTokens.display(color: textPrimary, size: 21),
      headlineSmall: LifeOsTokens.heading1(color: textPrimary, size: 18),
      titleLarge: LifeOsTokens.heading2(color: textPrimary),
      titleMedium: LifeOsTokens.heading3(color: textPrimary),
      titleSmall: LifeOsTokens.heading3(color: textPrimary, size: 13.5),
      bodyLarge: LifeOsTokens.bodyLarge(color: textPrimary),
      bodyMedium: LifeOsTokens.bodyMedium(color: textPrimary),
      bodySmall: LifeOsTokens.bodySmall(color: textSecondary),
      labelLarge: LifeOsTokens.button(color: textPrimary),
      labelMedium: LifeOsTokens.label(color: textSecondary),
      labelSmall: LifeOsTokens.caption(color: surfaces.textMuted),
    );

    final borderSide = BorderSide(color: surfaces.subtleBorder, width: 1);

    return base.copyWith(
      scaffoldBackgroundColor: surfaces.canvasBackground,
      canvasColor: surfaces.cardBackground,
      cardColor: surfaces.cardBackground,
      dividerColor: surfaces.subtleBorder,
      splashFactory: InkRipple.splashFactory,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: colorScheme.primary.withValues(alpha: 0.28),
        cursorColor: colorScheme.primary,
        selectionHandleColor: colorScheme.primary,
      ),
      iconTheme: IconThemeData(color: textSecondary, size: LifeOsTokens.iconLg),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: LifeOsTokens.heading2(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: surfaces.cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
          side: borderSide,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        textColor: textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        ),
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: LifeOsTokens.spaceMd,
          vertical: LifeOsTokens.spaceXs,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: surfaces.subtleBorder,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          textStyle: LifeOsTokens.button(color: colorScheme.onPrimary),
          shape: RoundedRectangleBorder(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: BorderSide(color: surfaces.softBorder, width: 1),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          textStyle: LifeOsTokens.button(color: textPrimary),
          shape: RoundedRectangleBorder(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: textSecondary,
          textStyle: LifeOsTokens.button(color: textSecondary),
          shape: RoundedRectangleBorder(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaces.cardElevated,
        selectedColor: colorScheme.primary.withValues(alpha: 0.14),
        labelStyle: LifeOsTokens.label(color: textSecondary),
        secondaryLabelStyle: LifeOsTokens.label(color: colorScheme.primary),
        side: borderSide,
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return isDark
                  ? const Color(0x14FFFFFF)
                  : colorScheme.primary.withValues(alpha: 0.12);
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return textPrimary;
            }
            return surfaces.textMuted;
          }),
          side: WidgetStateProperty.all(borderSide),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
          textStyle: WidgetStateProperty.all(
            LifeOsTokens.label(size: 12.5),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
            ),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaces.cardBackground,
        modalBackgroundColor: surfaces.cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(LifeOsTokens.radiusXl),
          ),
          side: BorderSide(color: surfaces.softBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaces.cardBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: LifeOsTokens.heading2(color: textPrimary),
        contentTextStyle: LifeOsTokens.bodyMedium(color: textSecondary),
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
          side: BorderSide(color: surfaces.softBorder, width: 1),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaces.cardElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        textStyle: LifeOsTokens.bodySmall(color: textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
          side: BorderSide(color: surfaces.softBorder, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaces.cardElevated,
        contentTextStyle: LifeOsTokens.bodySmall(color: textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
          side: BorderSide(color: surfaces.softBorder, width: 1),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 420),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1F222C) : const Color(0xFF111318),
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
          border: isDark
              ? Border.all(color: surfaces.softBorder, width: 1)
              : null,
        ),
        textStyle: LifeOsTokens.caption(
          color: isDark ? LifeOsTokens.textPrimary : Colors.white,
          size: 11.5,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF0E1016) : surfaces.cardElevated,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: borderSide,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: borderSide,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: BorderSide(
            color: colorScheme.primary.withValues(alpha: 0.75),
            width: 1.2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: BorderSide(color: colorScheme.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: BorderSide(color: colorScheme.error, width: 1.2),
        ),
        hintStyle: LifeOsTokens.bodySmall(color: surfaces.textMuted),
        labelStyle: LifeOsTokens.label(color: textSecondary),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: BorderSide(color: surfaces.softBorder, width: 1.25),
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(4),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary.withValues(alpha: 0.5);
          }
          return isDark ? const Color(0xFF232632) : const Color(0xFFD1D5DB);
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return textSecondary;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: isDark
            ? const Color(0x14FFFFFF)
            : const Color(0x14000000),
        circularTrackColor: isDark
            ? const Color(0x14FFFFFF)
            : const Color(0x14000000),
        linearMinHeight: 4,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: textPrimary,
        unselectedLabelColor: surfaces.textMuted,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        labelStyle: LifeOsTokens.button(color: textPrimary, size: 13),
        unselectedLabelStyle: LifeOsTokens.bodySmall(
          color: surfaces.textMuted,
          size: 13,
        ),
        dividerColor: surfaces.subtleBorder,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: LifeOsTokens.bottomNavHeight,
        indicatorColor: isDark
            ? const Color(0x14FFFFFF)
            : colorScheme.primary.withValues(alpha: 0.12),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return LifeOsTokens.caption(
            color: selected ? textPrimary : surfaces.textMuted,
            weight: selected
                ? LifeOsTokens.weightMedium
                : LifeOsTokens.weightRegular,
            size: 11,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? colorScheme.primary : surfaces.textMuted,
            size: 19,
          );
        }),
      ),
      extensions: <ThemeExtension<dynamic>>[surfaces],
    );
  }
}

/// Backward-compatible alias for code referencing `AppTheme`.
final class AppTheme {
  AppTheme._();
  static ThemeData dark() => LifeOsTheme.dark();
  static ThemeData light() => LifeOsTheme.light();
}

@immutable
class LifeOsSurfaceColors extends ThemeExtension<LifeOsSurfaceColors> {
  const LifeOsSurfaceColors({
    required this.canvasBackground,
    required this.sidebarBackground,
    required this.cardBackground,
    required this.cardElevated,
    required this.subtleBorder,
    required this.softBorder,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.error,
    required this.accentPrimary,
    required this.accentSecondary,
    required this.highlightCyan,
    required this.glassFill,
    required this.glassBorder,
  });

  final Color canvasBackground;
  final Color sidebarBackground;
  final Color cardBackground;
  final Color cardElevated;
  final Color subtleBorder;
  final Color softBorder;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color error;
  final Color accentPrimary;
  final Color accentSecondary;
  final Color highlightCyan;
  final Color glassFill;
  final Color glassBorder;

  static LifeOsSurfaceColors of(BuildContext context) {
    return Theme.of(context).extension<LifeOsSurfaceColors>() ??
        const LifeOsSurfaceColors(
          canvasBackground: LifeOsTokens.bgPrimary,
          sidebarBackground: LifeOsTokens.bgSecondary,
          cardBackground: LifeOsTokens.surface,
          cardElevated: LifeOsTokens.surfaceElevated,
          subtleBorder: LifeOsTokens.borderSubtle,
          softBorder: LifeOsTokens.borderSoft,
          textMuted: LifeOsTokens.textMuted,
          success: LifeOsTokens.success,
          warning: LifeOsTokens.warning,
          error: LifeOsTokens.error,
          accentPrimary: LifeOsTokens.primary,
          accentSecondary: LifeOsTokens.secondary,
          highlightCyan: LifeOsTokens.highlightCyan,
          glassFill: LifeOsTokens.surfaceGlass,
          glassBorder: LifeOsTokens.glassBorder,
        );
  }

  @override
  LifeOsSurfaceColors copyWith({
    Color? canvasBackground,
    Color? sidebarBackground,
    Color? cardBackground,
    Color? cardElevated,
    Color? subtleBorder,
    Color? softBorder,
    Color? textMuted,
    Color? success,
    Color? warning,
    Color? error,
    Color? accentPrimary,
    Color? accentSecondary,
    Color? highlightCyan,
    Color? glassFill,
    Color? glassBorder,
  }) {
    return LifeOsSurfaceColors(
      canvasBackground: canvasBackground ?? this.canvasBackground,
      sidebarBackground: sidebarBackground ?? this.sidebarBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      cardElevated: cardElevated ?? this.cardElevated,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      softBorder: softBorder ?? this.softBorder,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      highlightCyan: highlightCyan ?? this.highlightCyan,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
    );
  }

  @override
  LifeOsSurfaceColors lerp(
    covariant ThemeExtension<LifeOsSurfaceColors>? other,
    double t,
  ) {
    if (other is! LifeOsSurfaceColors) return this;
    return LifeOsSurfaceColors(
      canvasBackground:
          Color.lerp(canvasBackground, other.canvasBackground, t)!,
      sidebarBackground:
          Color.lerp(sidebarBackground, other.sidebarBackground, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardElevated: Color.lerp(cardElevated, other.cardElevated, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      softBorder: Color.lerp(softBorder, other.softBorder, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      highlightCyan: Color.lerp(highlightCyan, other.highlightCyan, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
    );
  }
}
