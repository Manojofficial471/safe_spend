import 'package:flutter/material.dart';

class AppColors {
  // Monochrome: pure black canvas, white ink, greys for hierarchy.
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF0E0E0E);
  static const surface2 = Color(0xFF1A1A1A);
  static const border = Color(0x1FFFFFFF);
  static const text = Color(0xFFFFFFFF);
  static const muted = Color(0xFF8C8C8C);

  static const primary = Color(0xFFFFFFFF);
  static const onPrimary = Color(0xFF000000);
  static const secondary = Color(0xFFD6D6D6);
  static const good = Color(0xFFFFFFFF);
  static const warn = Color(0xFFBDBDBD);
  static const bad = Color(0xFF8C8C8C);
  static const flame = Color(0xFFE0E0E0);

  static const primaryGradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFDADADA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Green → orange → red depending on how much of the limit is left (1 = all left).
  static Color health(double ratioLeft) {
    if (ratioLeft >= 0.5) return good;
    if (ratioLeft >= 0.2) return warn;
    return bad;
  }
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.secondary,
      surface: AppColors.surface,
      error: AppColors.bad,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      hintStyle: const TextStyle(color: AppColors.muted),
      labelStyle: const TextStyle(color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.text),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: AppColors.surface2,
      selectedColor: AppColors.primary,
      side: BorderSide.none,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.text),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surface2,
      contentTextStyle: TextStyle(color: AppColors.text),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
