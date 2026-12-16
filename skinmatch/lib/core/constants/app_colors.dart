import 'package:flutter/material.dart';

/// JANGAN gunakan Color() langsung, selalu pakai AppColors.
abstract class AppColors {
  static ThemeMode _themeMode = ThemeMode.system;
  static Brightness _platformBrightness = Brightness.light;

  static void configure({
    required ThemeMode themeMode,
    required Brightness platformBrightness,
  }) {
    _themeMode = themeMode;
    _platformBrightness = platformBrightness;
  }

  static bool get _isDark => switch (_themeMode) {
    ThemeMode.dark => true,
    ThemeMode.light => false,
    ThemeMode.system => _platformBrightness == Brightness.dark,
  };

  // ── Primary Brand ──────────────────────────────────────────────────────────
  static const Color primaryDark = Color(0xFF1F382B);
  static const Color primarySage = Color(0xFF4E7D5B);
  static const Color primarySageLight = Color(0xFF5C8374);
  static Color get primaryAccent =>
      _isDark ? const Color(0xFF9AD5AE) : primarySage;

  // ── Background & Surface ───────────────────────────────────────────────────
  static Color get backgroundSoft =>
      _isDark ? const Color(0xFF121A16) : const Color(0xFFF7F9F6);
  static Color get backgroundClean =>
      _isDark ? const Color(0xFF1B2720) : const Color(0xFFF3F4F1);
  static Color get cardSurface =>
      _isDark ? const Color(0xFF202C25) : const Color(0xFFFFFFFF);

  // ── Status / Semantic ──────────────────────────────────────────────────────
  /// Hasil Cocok
  static Color get statusSafe =>
      _isDark ? const Color(0xFF8FD3A5) : const Color(0xFF4E7D5B);
  static Color get statusSafeBg =>
      _isDark ? const Color(0xFF263B2D) : const Color(0xFFE8F0EA);

  /// Peringatan tambahan
  static const Color statusWarning = Color(0xFFD97706);
  static Color get statusWarningDark =>
      _isDark ? const Color(0xFFF2C879) : const Color(0xFFB45309);
  static Color get statusWarningBg =>
      _isDark ? const Color(0xFF3B301A) : const Color(0xFFFEF3C7);

  /// Hasil Tidak Cocok
  static const Color statusDanger = Color(0xFFDC2626);
  static Color get statusDangerBg =>
      _isDark ? const Color(0xFF3D2525) : const Color(0xFFFEE2E2);

  // ── Neutral / Text ─────────────────────────────────────────────────────────
  static Color get textPrimary =>
      _isDark ? const Color(0xFFE6EEE8) : const Color(0xFF1F382B);
  static Color get textSecondary =>
      _isDark ? const Color(0xFFB0BDB4) : const Color(0xFF6B7280);
  static Color get textTertiary =>
      _isDark ? const Color(0xFF89968D) : const Color(0xFF9CA3AF);
  static const Color textOnDark = Color(0xFFFFFFFF);

  // ── Border & Divider ───────────────────────────────────────────────────────
  static Color get borderLight =>
      _isDark ? const Color(0xFF3A473F) : const Color(0xFFE5E7EB);
  static Color get borderMuted =>
      _isDark ? const Color(0xFF303C34) : const Color(0xFFF0F0EE);

  // ── Ingredient Tag Colors ──────────────────────────────────────────────────
  /// Hero Ingredients (Niacinamide, Ceramide, Centella)
  static Color get tagHeroBg =>
      _isDark ? const Color(0xFF214334) : const Color(0xFFD1FAE5);
  static Color get tagHeroText =>
      _isDark ? const Color(0xFFA8E6C8) : const Color(0xFF065F46);

  /// Safe Carrier Ingredients
  static Color get tagSafeBg =>
      _isDark ? const Color(0xFF303B34) : const Color(0xFFF3F4F1);
  static Color get tagSafeText =>
      _isDark ? const Color(0xFFD0D8D2) : const Color(0xFF374151);

  /// Warning / Alergen Ingredients
  static Color get tagWarningBg =>
      _isDark ? const Color(0xFF3B301A) : const Color(0xFFFEF3C7);
  static Color get tagWarningText =>
      _isDark ? const Color(0xFFF4CB85) : const Color(0xFF92400E);

  /// Irritant Ingredients
  static Color get tagDangerBg =>
      _isDark ? const Color(0xFF3D2525) : const Color(0xFFFEE2E2);
  static Color get tagDangerText =>
      _isDark ? const Color(0xFFF1AAAA) : const Color(0xFF991B1B);

  // ── Shadow ─────────────────────────────────────────────────────────────────
  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 20,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> get buttonGlow => [
    BoxShadow(
      color: primarySage.withValues(alpha: 0.35),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}
