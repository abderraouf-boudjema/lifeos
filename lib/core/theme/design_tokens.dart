import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// LifeOS Design Tokens — Refined Charcoal & Indigo Productivity System
///
/// Visual direction inspired by Linear & Raycast: calm deep charcoal surfaces,
/// whisper-thin translucent hairline borders, restrained indigo/violet accents,
/// sparing cyan highlights, and tight Inter typography.
final class LifeOsTokens {
  LifeOsTokens._();

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Dark Palette (Primary — Deep Charcoal / Midnight)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const Color bgPrimary = Color(0xFF090A0E);
  static const Color bgSecondary = Color(0xFF0C0E13);
  static const Color surface = Color(0xFF111319);
  static const Color surfaceElevated = Color(0xFF171A22);
  static const Color surfaceGlass = Color(0xB80E1016);
  static const Color surfaceOverlay = Color(0xD9090A0E);

  // Subtle indigo / violet primary identity + restrained cyan highlight
  static const Color primary = Color(0xFF6E72EE);
  static const Color primaryHover = Color(0xFF8185F4);
  static const Color primaryDim = Color(0xFF5659C9);
  static const Color primarySoft = Color(0x1F6E72EE);
  static const Color secondary = Color(0xFF9B82F3);
  static const Color secondaryDim = Color(0xFF7D63DB);
  static const Color secondarySoft = Color(0x1F9B82F3);
  static const Color highlightCyan = Color(0xFF4CC2E0);

  // Semantic accents (desaturated for calm readability)
  static const Color success = Color(0xFF34C78D);
  static const Color successSoft = Color(0x1A34C78D);
  static const Color warning = Color(0xFFE5A93B);
  static const Color warningSoft = Color(0x1AE5A93B);
  static const Color error = Color(0xFFEC6276);
  static const Color errorSoft = Color(0x1AEC6276);

  // High-contrast neutral typography scale
  static const Color textPrimary = Color(0xFFF2F3F7);
  static const Color textSecondary = Color(0xFF9AA0AE);
  static const Color textMuted = Color(0xFF686E7D);

  // Whisper-thin hairline borders
  static const Color borderSubtle = Color(0x12FFFFFF); // ~7% white
  static const Color borderSoft = Color(0x1EFFFFFF); // ~12% white
  static const Color borderAccent = Color(0x596E72EE); // ~35% indigo
  static const Color glassBorder = Color(0x16FFFFFF); // ~8.5% white
  static const Color overlayDim = Color(0xB3040508);

  // Subtle module identity tints (quiet, cohesive)
  static const Color accentAcademic = Color(0xFF4CC2E0);
  static const Color accentQuran = Color(0xFF34C78D);
  static const Color accentPrayer = Color(0xFF9B82F3);
  static const Color accentHealth = Color(0xFF3FC1B0);

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Typography (Inter — clean, crisp, precision spacing)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const String fontBody = 'Inter';
  static const String fontDisplay = 'Inter';
  static const String fontAccent = 'Inter';

  static const double fontSizeDisplayLg = 28;
  static const double fontSizeDisplay = 22;
  static const double fontSizeH1 = 19;
  static const double fontSizeH2 = 16;
  static const double fontSizeH3 = 14.5;
  static const double fontSizeBodyLg = 15;
  static const double fontSizeBody = 13.5;
  static const double fontSizeBodySm = 12.5;
  static const double fontSizeCaption = 12;
  static const double fontSizeCaptionSm = 11.5;
  static const double fontSizeLabel = 12;
  static const double fontSizeButton = 13;

  static const FontWeight weightRegular = FontWeight.w400;
  static const FontWeight weightMedium = FontWeight.w500;
  static const FontWeight weightSemibold = FontWeight.w600;
  static const FontWeight weightBold = FontWeight.w700;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Spacing
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const double spaceXxs = 2;
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMdSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;
  static const double spaceXxl = 48;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Icon Sizes
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const double iconXs = 14;
  static const double iconSm = 16;
  static const double iconMd = 17;
  static const double iconLg = 19;
  static const double iconXl = 22;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Border Radii
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const double radiusXs = 5;
  static const double radiusSm = 7;
  static const double radiusMd = 10;
  static const double radiusLg = 12;
  static const double radiusXl = 16;
  static const double radiusFull = 999;

  static BorderRadius borderRadius([double value = radiusMd]) =>
      BorderRadius.circular(value);

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Elevation Shadows (minimal — rely on hairline borders & tonal depth)
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const List<BoxShadow> shadowSm = [
    BoxShadow(
      color: Color(0x1F000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  static const List<BoxShadow> shadowMd = [
    BoxShadow(
      color: Color(0x2E000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> shadowLg = [
    BoxShadow(
      color: Color(0x47000000),
      blurRadius: 32,
      offset: Offset(0, 12),
    ),
  ];

  static List<BoxShadow> glow({
    Color color = primary,
    double blurRadius = 14,
    double opacity = 0.12,
  }) =>
      [
        BoxShadow(
          color: color.withValues(alpha: opacity),
          blurRadius: blurRadius,
          spreadRadius: 0,
        ),
      ];

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Motion
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const Duration animFast = Duration(milliseconds: 140);
  static const Duration animNormal = Duration(milliseconds: 220);
  static const Duration animSlow = Duration(milliseconds: 340);
  static const Duration animPage = Duration(milliseconds: 220);
  static const Duration animChart = Duration(milliseconds: 520);

  static const Curve curveStandard = Curves.easeOutCubic;
  static const Curve curveEmphasis = Curves.easeInOutCubic;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Layout Metrics
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static const double sidebarWidth = 240;
  static const double collapsedSidebarWidth = 68;
  static const double desktopBreakpoint = 840;
  static const double largeDesktopBreakpoint = 1280;
  static const double maxContentWidth = 1160;
  static const double headerHeight = 54;
  static const double bottomNavHeight = 66;
  static const double cardContentPadding = 20;

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // Typography Helpers
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  static TextStyle displayLarge({
    Color color = textPrimary,
    FontWeight weight = weightSemibold,
    double size = fontSizeDisplayLg,
    double letterSpacing = -0.8,
    double height = 1.15,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          height: height,
        ),
      );

  static TextStyle display({
    Color color = textPrimary,
    FontWeight weight = weightSemibold,
    double size = fontSizeDisplay,
    double letterSpacing = -0.5,
    double height = 1.2,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          height: height,
        ),
      );

  static TextStyle numeric({
    Color color = textPrimary,
    FontWeight weight = weightSemibold,
    double size = 24,
    double letterSpacing = -0.5,
    double height = 1.15,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          height: height,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );

  static TextStyle heading1({
    Color color = textPrimary,
    FontWeight weight = weightSemibold,
    double size = fontSizeH1,
    double letterSpacing = -0.35,
    double height = 1.25,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          height: height,
        ),
      );

  static TextStyle heading2({
    Color color = textPrimary,
    FontWeight weight = weightSemibold,
    double size = fontSizeH2,
    double letterSpacing = -0.25,
    double height = 1.3,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          height: height,
        ),
      );

  static TextStyle heading3({
    Color color = textPrimary,
    FontWeight weight = weightMedium,
    double size = fontSizeH3,
    double letterSpacing = -0.15,
    double height = 1.35,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
          height: height,
        ),
      );

  static TextStyle bodyLarge({
    Color color = textPrimary,
    FontWeight weight = weightRegular,
    double size = fontSizeBodyLg,
    double height = 1.5,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
        ),
      );

  static TextStyle bodyMedium({
    Color color = textPrimary,
    FontWeight weight = weightRegular,
    double size = fontSizeBody,
    double height = 1.48,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
        ),
      );

  static TextStyle bodySmall({
    Color color = textSecondary,
    FontWeight weight = weightRegular,
    double size = fontSizeBodySm,
    double height = 1.45,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
        ),
      );

  static TextStyle caption({
    Color color = textMuted,
    FontWeight weight = weightRegular,
    double size = fontSizeCaption,
    double letterSpacing = 0.0,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
        ),
      );

  static TextStyle label({
    Color color = textSecondary,
    FontWeight weight = weightMedium,
    double size = fontSizeLabel,
    double letterSpacing = 0.05,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
        ),
      );

  static TextStyle sectionOverline({
    Color color = textMuted,
    double size = 10.5,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weightMedium,
          color: color,
          letterSpacing: 0.75,
        ),
      );

  static TextStyle button({
    Color color = textPrimary,
    FontWeight weight = weightMedium,
    double size = fontSizeButton,
    double letterSpacing = -0.05,
  }) =>
      GoogleFonts.inter(
        textStyle: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          letterSpacing: letterSpacing,
        ),
      );
}

/// Restrained intentional gradients.
final class LifeOsGradients {
  LifeOsGradients._();

  static const LinearGradient brandAccent = LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [Color(0xFF6E72EE), Color(0xFF9B82F3)],
  );

  static const LinearGradient glassSurface = LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: [
      Color(0xCC12141B),
      Color(0xB80C0E13),
    ],
  );
}

/// Light theme surface tokens (secondary option; dark mode is primary).
final class LifeOsLightTokens {
  LifeOsLightTokens._();

  static const Color bgPrimary = Color(0xFFF6F7F9);
  static const Color bgSecondary = Color(0xFFEEEFF3);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceElevated = Color(0xFFF9FAFB);
  static const Color primary = Color(0xFF5457D6);
  static const Color secondary = Color(0xFF7B5CD6);
  static const Color textPrimary = Color(0xFF111318);
  static const Color textSecondary = Color(0xFF4E5566);
  static const Color textMuted = Color(0xFF747B8C);
  static const Color borderSubtle = Color(0x14000000);
  static const Color borderSoft = Color(0x24000000);
}

/// Backward-compatible spacing & layout constants referenced by feature screens.
final class AppSpacing {
  AppSpacing._();

  static const double xs = LifeOsTokens.spaceXs;
  static const double sm = LifeOsTokens.spaceSm;
  static const double md = LifeOsTokens.spaceMd;
  static const double lg = LifeOsTokens.spaceLg;
  static const double xl = LifeOsTokens.spaceXl;
  static const double xxl = LifeOsTokens.spaceXxl;

  static const double spaceXs = LifeOsTokens.spaceXs;
  static const double spaceSm = LifeOsTokens.spaceSm;
  static const double spaceMd = LifeOsTokens.spaceMd;
  static const double spaceLg = LifeOsTokens.spaceLg;
  static const double spaceXl = LifeOsTokens.spaceXl;
  static const double spaceXxl = LifeOsTokens.spaceXxl;

  static const double sidebarWidth = LifeOsTokens.sidebarWidth;
  static const double collapsedSidebarWidth =
      LifeOsTokens.collapsedSidebarWidth;
  static const double desktopBreakpoint = LifeOsTokens.desktopBreakpoint;
  static const double maxContentWidth = LifeOsTokens.maxContentWidth;
  static const double sectionHeaderHeight = LifeOsTokens.headerHeight;
  static const double cardContentPadding = LifeOsTokens.cardContentPadding;

  static const double radiusSm = LifeOsTokens.radiusSm;
  static const double radiusMd = LifeOsTokens.radiusMd;
  static const double radiusLg = LifeOsTokens.radiusLg;
  static const double radiusXl = LifeOsTokens.radiusXl;
  static const double radiusFull = LifeOsTokens.radiusFull;

  static const Duration animFast = LifeOsTokens.animFast;
  static const Duration animNormal = LifeOsTokens.animNormal;
  static const Duration animSlow = LifeOsTokens.animSlow;
  static const Duration animPage = LifeOsTokens.animPage;
}
