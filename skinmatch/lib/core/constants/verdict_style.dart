import 'package:flutter/material.dart';

import '../../shared/models/skinmatch_models.dart';
import 'app_colors.dart';

/// Warna label verdict dipakai bersama oleh hero analisis, kartu ringkasan,
/// beranda, dan riwayat. Satu band threshold selalu tampil dengan warna yang
/// sama, termasuk band "perlu perhatian" yang sebelumnya ikut berwarna hijau.
abstract class VerdictStyle {
  /// Warna teks/ikon pada permukaan kartu biasa.
  static Color foreground(SuitabilityVerdict verdict) => switch (verdict) {
    SuitabilityVerdict.cocok => AppColors.statusSafe,
    SuitabilityVerdict.perluPerhatian => AppColors.statusWarningDark,
    SuitabilityVerdict.tidakCocok ||
    SuitabilityVerdict.sangatTidakCocok => AppColors.statusDanger,
  };

  /// Warna latar chip pada permukaan kartu biasa.
  static Color background(SuitabilityVerdict verdict) => switch (verdict) {
    SuitabilityVerdict.cocok => AppColors.statusSafeBg,
    SuitabilityVerdict.perluPerhatian => AppColors.statusWarningBg,
    SuitabilityVerdict.tidakCocok ||
    SuitabilityVerdict.sangatTidakCocok => AppColors.statusDangerBg,
  };

  /// Warna chip di atas gradien hero yang gelap. Versi terang dipakai agar
  /// tetap kontras tanpa bergantung pada mode tema.
  static Color onDarkForeground(SuitabilityVerdict verdict) =>
      switch (verdict) {
        SuitabilityVerdict.cocok => const Color(0xFF9AD5AE),
        SuitabilityVerdict.perluPerhatian => const Color(0xFFF2C879),
        SuitabilityVerdict.tidakCocok ||
        SuitabilityVerdict.sangatTidakCocok => const Color(0xFFF1AAAA),
      };

  /// Latar chip hero: warna teks yang sama dengan transparansi rendah.
  static Color onDarkBackground(SuitabilityVerdict verdict) =>
      onDarkForeground(verdict).withValues(alpha: 0.16);
}
