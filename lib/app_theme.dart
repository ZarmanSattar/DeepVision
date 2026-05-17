// Legacy theme file kept for backward compatibility.
// The canonical theme definition lives in lib/theme/app_theme.dart.
// This file mirrors that implementation for the root-level import path.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized design-system constants and [ThemeData] factory for DeepVision.
///
/// All colors are defined as static constants so widgets can reference them
/// directly (e.g. [AppTheme.primary]) without requiring a [BuildContext].
class AppTheme {
  // ── Palette ────────────────────────────────────────────────────────────────

  /// Deep navy used as the global scaffold background.
  static const Color background = Color(0xFF0A0E1A);

  /// Slightly lighter navy for card and bottom-sheet surfaces.
  static const Color surface = Color(0xFF111827);

  /// Elevated surface color for nested cards and input fields.
  static const Color surfaceElevated = Color(0xFF1C2333);

  /// Cyan accent — primary interactive color (buttons, links, highlights).
  static const Color primary = Color(0xFF00D4FF);

  /// Darker shade of [primary] used for pressed/hover states.
  static const Color primaryDark = Color(0xFF0099CC);

  /// Purple accent used for gradients and secondary highlights.
  static const Color accent = Color(0xFF7C3AED);

  /// Lighter purple glow variant of [accent].
  static const Color accentGlow = Color(0xFF9F67FF);

  /// Red used for error states and deepfake-detected verdicts.
  static const Color danger = Color(0xFFFF4757);

  /// Green used for success states and authentic-image verdicts.
  static const Color success = Color(0xFF2ED573);

  /// Amber used for warning indicators.
  static const Color warning = Color(0xFFFFD32A);

  /// Near-white for primary body and heading text.
  static const Color textPrimary = Color(0xFFEEF2FF);

  /// Muted blue-grey for secondary/hint text.
  static const Color textSecondary = Color(0xFF8B9CC8);

  /// Subtle border color used on cards and input fields.
  static const Color border = Color(0xFF1E2D4A);

  // ── Theme factory ──────────────────────────────────────────────────────────

  /// Returns a fully configured dark [ThemeData] using the Space Grotesk font
  /// and the color palette defined above.
  ///
  /// Applied globally via [MaterialApp.theme] in [main.dart].
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        surface: surface,
        primary: primary,
        secondary: accent,
        error: danger,
      ),
      // Use Space Grotesk from Google Fonts for all text styles.
      textTheme: GoogleFonts.spaceGroteskTextTheme(
        const TextTheme(
          displayLarge: TextStyle(color: textPrimary),
          displayMedium: TextStyle(color: textPrimary),
          bodyLarge: TextStyle(color: textPrimary),
          bodyMedium: TextStyle(color: textSecondary),
        ),
      ),
      // Transparent app bar so screens can render custom gradient headers.
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: GoogleFonts.spaceGrotesk(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: const IconThemeData(color: textPrimary),
      ),
      // Global elevated button style with rounded corners and bold typography.
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: background,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          textStyle: GoogleFonts.spaceGrotesk(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}
