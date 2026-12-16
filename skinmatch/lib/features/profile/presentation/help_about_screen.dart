import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/app_router.dart';
import '../../auth/widgets/onboarding_tutorial_dialog.dart';

class HelpAboutScreen extends StatelessWidget {
  const HelpAboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundSoft,
        leading: IconButton(
          tooltip: context.tr('Kembali'),
          onPressed: () => context.go(AppRoutes.profile),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        centerTitle: true,
        title: Text(context.tr('Bantuan & Tentang')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          _SectionHeading(title: context.tr('Bantuan')),
          const SizedBox(height: 8),
          _HelpCard(
            children: [
              _HelpActionRow(
                icon: Icons.schedule_rounded,
                title: context.tr('Cara kerja skor'),
                subtitle: context.tr('Bagaimana kecocokan dihitung'),
                onTap: () => _showInfo(
                  context,
                  title: context.tr('Cara kerja skor'),
                  message: context.tr(
                    'Model menilai formula produk berdasarkan tipe kulit pada profil Anda. Skor model dibandingkan dengan batas penilaian untuk menentukan hasil Cocok atau Tidak Cocok. Skor bukan diagnosis medis atau jaminan keamanan. Produk katalog dinilai sebagai formula secara keseluruhan, bukan penilaian keamanan setiap bahan secara terpisah.',
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              _HelpActionRow(
                icon: Icons.chat_bubble_outline_rounded,
                title: context.tr('FAQ'),
                subtitle: context.tr('Pertanyaan yang sering diajukan'),
                onTap: () => _showFaq(context),
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              _HelpActionRow(
                icon: Icons.fact_check_outlined,
                title: context.tr('Tutorial penggunaan'),
                subtitle: context.tr('Lihat lagi panduan 3 langkah'),
                onTap: () => _showTutorial(context),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeading(title: context.tr('Tentang')),
          const SizedBox(height: 8),
          _HelpCard(
            children: [
              _HelpActionRow(
                icon: Icons.description_outlined,
                title: context.tr('Syarat & ketentuan'),
                subtitle: '',
                onTap: () => _showTerms(context),
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              _HelpActionRow(
                icon: Icons.info_outline_rounded,
                title: context.tr('Versi aplikasi'),
                subtitle: '1.0.0',
                showChevron: false,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.statusWarningBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text.rich(
              TextSpan(
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.statusWarningDark,
                  height: 1.55,
                ),
                children: [
                  TextSpan(
                    text: '${context.tr('Catatan penting')}: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: context.tr(
                      'SkinMatch memberi panduan berdasarkan komposisi produk, bukan diagnosis medis. Untuk masalah kulit yang berat atau alergi, konsultasikan ke dokter kulit.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showInfo(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('Tutup')),
          ),
        ],
      ),
    );
  }

  Future<void> _showTutorial(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: AppColors.textPrimary.withValues(alpha: 0.58),
      builder: (dialogContext) => OnboardingTutorialDialog(
        onComplete: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  Future<void> _showTerms(BuildContext context) {
    final sections = [
      (
        title: context.tr('1. Penggunaan layanan'),
        body: context.tr(
          'SkinMatch memberikan panduan kecocokan produk berdasarkan komposisi yang tersedia dan profil kulit Anda. Dengan menggunakan aplikasi, Anda setuju menggunakan informasi ini sebagai panduan, bukan sebagai satu-satunya dasar keputusan.',
        ),
      ),
      (
        title: context.tr('2. Bukan saran medis'),
        body: context.tr(
          'Hasil analisis bukan diagnosis, resep, atau jaminan keamanan produk. SkinMatch tidak menggantikan pemeriksaan maupun saran dokter atau tenaga kesehatan.',
        ),
      ),
      (
        title: context.tr('3. Akurasi informasi'),
        body: context.tr(
          'Hasil dapat tidak lengkap atau keliru karena kualitas foto, pembacaan teks, data katalog, atau keterbatasan model. Periksa kembali daftar bahan pada kemasan produk.',
        ),
      ),
      (
        title: context.tr('4. Profil dan akun'),
        body: context.tr(
          'Anda bertanggung jawab menjaga keamanan akun dan memastikan informasi profil kulit yang diberikan tetap akurat. Pengelolaan data dijelaskan pada halaman Privasi & Data.',
        ),
      ),
      (
        title: context.tr('5. Keputusan penggunaan produk'),
        body: context.tr(
          'Keputusan untuk membeli atau menggunakan produk tetap berada pada Anda. Lakukan uji tempel bila diperlukan, hentikan penggunaan jika timbul reaksi, dan konsultasikan masalah serius kepada dokter kulit.',
        ),
      ),
      (
        title: context.tr('6. Ketersediaan layanan'),
        body: context.tr(
          'Fitur dan layanan dapat berubah atau tidak tersedia sementara. SkinMatch tidak menjamin hasil analisis selalu tersedia atau sesuai untuk setiap kondisi kulit.',
        ),
      ),
    ];

    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Syarat & ketentuan')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Harap baca ketentuan penting berikut sebelum menggunakan SkinMatch.',
                  ),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                for (final section in sections) ...[
                  Text(
                    section.title,
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    section.body,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('Tutup')),
          ),
        ],
      ),
    );
  }

  Future<void> _showFaq(BuildContext context) {
    final answers = [
      (
        question: context.tr(
          'Apakah hasil analisis merupakan diagnosis medis?',
        ),
        answer: context.tr(
          'Tidak. Hasil hanya panduan kecocokan komposisi dan tidak menggantikan konsultasi dokter kulit.',
        ),
      ),
      (
        question: context.tr('Mengapa hasilnya mengikuti tipe kulit saya?'),
        answer: context.tr(
          'Tipe kulit yang tersimpan di profil digunakan sebagai acuan model saat menilai kecocokan formula.',
        ),
      ),
      (
        question: context.tr('Apakah produk katalog dinilai per bahan?'),
        answer: context.tr(
          'Tidak. Produk katalog dinilai berdasarkan formula secara keseluruhan, bukan keamanan setiap bahan secara terpisah.',
        ),
      ),
      (
        question: context.tr('Bagaimana agar hasil pindai lebih akurat?'),
        answer: context.tr(
          'Pastikan tulisan daftar bahan terlihat jelas, tidak terlipat, dan mendapat pencahayaan yang cukup.',
        ),
      ),
    ];

    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('FAQ')),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in answers) ...[
                Text(
                  item.question,
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.answer,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (item != answers.last) const SizedBox(height: 14),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.tr('Tutup')),
          ),
        ],
      ),
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(children: children),
    );
  }
}

class _HelpActionRow extends StatelessWidget {
  const _HelpActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.statusSafeBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.statusSafe, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textTertiary,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.labelSmall.copyWith(
          color: AppColors.primaryAccent,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
