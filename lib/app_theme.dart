import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const darkBlue = Color(0xFF0A2B4E);
  static const accent = Color(0xFF1E88E5);
  static const white = Color(0xFFFFFFFF);
  static const bg = Color(0xFFF6F8FB);
  static const text = Color(0xFF1A2433);
  static const grey = Color(0xFF7A869A);
  static const online = Color(0xFF22C55E);
  static const danger = Color(0xFFE11D48);
  static const fieldFill = Color(0xFFEFF3F8);
  static const border = Color(0xFFE2E8F0);

  // Dark palette (kept for reference, app is light-only)
  static const darkBg = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const darkHeader = Color(0xFF0A1A2E);
}

class AppTheme {
  static ThemeData get light {
    final base = ThemeData(useMaterial3: true);

    // Typography pairing:
    //  - Body text  : Inter (clean & highly readable)
    //  - Headings   : Plus Jakarta Sans (modern, premium feel)
    final inter = GoogleFonts.interTextTheme(base.textTheme);
    // Headings use Plus Jakarta Sans with slightly tighter tracking for a
    // modern, premium feel; body uses Inter for clean readability.
    TextStyle heading(TextStyle? from, FontWeight w, [double spacing = -0.2]) =>
        GoogleFonts.plusJakartaSans(
            textStyle: from, fontWeight: w, letterSpacing: spacing);
    final textTheme = inter
        .copyWith(
          displayLarge: heading(inter.displayLarge, FontWeight.w800, -0.5),
          displayMedium: heading(inter.displayMedium, FontWeight.w800, -0.5),
          displaySmall: heading(inter.displaySmall, FontWeight.w700, -0.4),
          headlineLarge: heading(inter.headlineLarge, FontWeight.w800, -0.4),
          headlineMedium: heading(inter.headlineMedium, FontWeight.w700, -0.3),
          headlineSmall: heading(inter.headlineSmall, FontWeight.w700, -0.3),
          titleLarge: heading(inter.titleLarge, FontWeight.w700),
          titleMedium: heading(inter.titleMedium, FontWeight.w600),
          titleSmall: heading(inter.titleSmall, FontWeight.w600),
          labelLarge: heading(inter.labelLarge, FontWeight.w600, 0),
          bodyLarge: inter.bodyLarge?.copyWith(height: 1.45),
          bodyMedium: inter.bodyMedium?.copyWith(height: 1.45),
        )
        .apply(bodyColor: AppColors.text, displayColor: AppColors.text);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        primary: AppColors.accent,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkBlue,
        foregroundColor: AppColors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.plusJakartaSans(
            fontSize: 18.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: AppColors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.fieldFill,
        hintStyle: const TextStyle(color: AppColors.grey),
        prefixIconColor: AppColors.grey,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.white,
          elevation: 2,
          shadowColor: AppColors.accent.withValues(alpha: 0.4),
          minimumSize: const Size.fromHeight(54),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle:
              GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: AppColors.border),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle:
              GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          textStyle: GoogleFonts.plusJakartaSans(
              fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.darkBlue,
        contentTextStyle:
            GoogleFonts.inter(color: Colors.white, fontSize: 13.5),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: const EdgeInsets.all(16),
        elevation: 4,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        elevation: 3,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.fieldFill,
        labelStyle: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.text),
        side: BorderSide.none,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
      ),
      splashColor: AppColors.accent.withValues(alpha: 0.08),
      highlightColor: AppColors.accent.withValues(alpha: 0.05),
    );
  }
}
