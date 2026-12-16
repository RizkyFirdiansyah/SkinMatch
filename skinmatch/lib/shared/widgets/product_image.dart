import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';

/// Thumbnail produk dengan placeholder saat memuat dan fallback saat gagal.
///
/// Sebelumnya hanya layar produk tersimpan yang menampilkan gambar; kartu
/// pencarian, riwayat, beranda, dan hero hasil analisis selalu memakai huruf
/// inisial brand sehingga foto produk tidak pernah muncul. Widget ini
/// menyatukan perilakunya:
/// - URL `null`/kosong → fallback (inisial brand atau ikon);
/// - gambar belum selesai diunduh → kotak berwarna tanpa lompatan layout;
/// - gambar gagal dimuat (404, host tidak terjangkau, format rusak) → fallback.
///
/// `cacheWidth` dibatasi ke ukuran tampil agar daftar panjang hemat memori.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.imageUrl,
    this.width = 48,
    this.height = 48,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.fallbackText,
    this.fallbackIcon = Icons.spa_outlined,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String? imageUrl;
  final double width;
  final double height;
  final BorderRadius borderRadius;

  /// Teks fallback (mis. nama brand). Karakter pertama ditampilkan kapital.
  /// Bila kosong, [fallbackIcon] yang dipakai.
  final String? fallbackText;
  final IconData fallbackIcon;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: width,
        height: height,
        child: url == null || url.isEmpty
            ? _fallback()
            : Image.network(
                url,
                width: width,
                height: height,
                fit: BoxFit.cover,
                cacheWidth: (width * pixelRatio).round(),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return _placeholder();
                },
                errorBuilder: (_, _, _) => _fallback(),
              ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: backgroundColor ?? AppColors.backgroundClean,
    );
  }

  Widget _fallback() {
    final text = fallbackText?.trim() ?? '';
    final color = foregroundColor ?? AppColors.primaryAccent;
    return Container(
      width: width,
      height: height,
      color: backgroundColor ?? AppColors.backgroundClean,
      alignment: Alignment.center,
      child: text.isEmpty
          ? Icon(fallbackIcon, size: width * 0.5, color: color)
          : Text(
              text[0].toUpperCase(),
              style: AppTypography.headingMedium.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: width * 0.42,
              ),
            ),
    );
  }
}
