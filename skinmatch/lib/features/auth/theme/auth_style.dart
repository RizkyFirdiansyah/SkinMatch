import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warna khusus fitur auth (sama persis dengan versi pertama).
abstract class AuthColors {
  static Brightness _brightness = Brightness.light;

  static void configure(Brightness brightness) {
    _brightness = brightness;
  }

  static bool get _isDark => _brightness == Brightness.dark;

  static Color get primary =>
      _isDark ? const Color(0xFF83C99F) : const Color(0xFF2D6A4F);
  static Color get primaryEnd =>
      _isDark ? const Color(0xFF4E9B70) : const Color(0xFF40916C);
  static Color get background =>
      _isDark ? const Color(0xFF121A16) : const Color(0xFFF8F6F0);
  static Color get surface =>
      _isDark ? const Color(0xFF202C25) : Colors.white;
  static Color get textDark =>
      _isDark ? const Color(0xFFE6EEE8) : const Color(0xFF1F2A24);
  static Color get textGrey =>
      _isDark ? const Color(0xFFB0BDB4) : const Color(0xFF6B7770);
  static Color get border =>
      _isDark ? const Color(0xFF3A473F) : const Color(0xFFE3E6E1);
  static const Color danger = Color(0xFFD32F2F);

  static Color get tabTrack =>
      _isDark ? const Color(0xFF26342B) : const Color(0xFFE9ECE6);
  static Color get blobTop =>
      _isDark ? const Color(0xFF244534) : const Color(0xFFBFE3CE);
  static Color get blobBottom =>
      _isDark ? const Color(0xFF243A30) : const Color(0xFFD8EFE0);

  static const Color strengthMedium = Color(0xFFF2A33A);
  static const Color strengthGood = Color(0xFF74B98F);
}

/// Tema khusus fitur auth (font Plus Jakarta Sans di semua tulisan).
/// Dipasang lewat widget Theme di AuthBackground.
abstract class AuthTheme {
  static ThemeData forBrightness(Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        brightness: brightness,
        seedColor: AuthColors.primary,
        primary: AuthColors.primary,
      ),
      scaffoldBackgroundColor: AuthColors.background,
      textTheme: GoogleFonts.plusJakartaSansTextTheme().apply(
        bodyColor: AuthColors.textDark,
        displayColor: AuthColors.textDark,
      ),
    );
  }
}