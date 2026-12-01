import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';

class PrivacyDataScreen extends ConsumerWidget {
  const PrivacyDataScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(scanHistoryProvider);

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
        title: Text(context.tr('Privasi & Data')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.statusSafeBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  color: AppColors.statusSafe,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr(
                      'Profil kulit dan riwayat pemindaian ditautkan ke akun untuk mendukung analisis dan akses riwayat.',
                    ),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeading(title: context.tr('Kebijakan & Data')),
          const SizedBox(height: 8),
          _ActionCard(
            children: [
              _PrivacyActionRow(
                icon: Icons.description_outlined,
                title: context.tr('Kebijakan privasi'),
                subtitle: context.tr('Cara kami mengelola datamu'),
                onTap: () => _showMessage(
                  context,
                  title: context.tr('Kebijakan privasi'),
                  message: context.tr(
                    'SkinMatch menyimpan data profil kulit, riwayat pemindaian, dan ulasan pada akun Anda. Data profil digunakan untuk menyesuaikan analisis, sementara riwayat dan ulasan ditampilkan kembali di aplikasi. Penghapusan seluruh riwayat atau akun belum didukung.',
                  ),
                ),
              ),
              Divider(height: 1, color: AppColors.borderMuted),
              _PrivacyActionRow(
                icon: Icons.history_rounded,
                title: context.tr('Hapus riwayat scan'),
                subtitle: history.when(
                  data: (items) =>
                      '${items.length} ${context.tr('produk dipindai')}',
                  loading: () => context.tr('Memuat riwayat scan...'),
                  error: (_, _) => context.tr('Riwayat scan tidak dapat dimuat'),
                ),
                onTap: () => _showMessage(
                  context,
                  title: context.tr('Hapus riwayat scan'),
                  message: context.tr(
                    'Penghapusan seluruh riwayat scan belum didukung di aplikasi. Tidak ada data yang dihapus.',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionHeading(
            title: context.tr('Zona berbahaya'),
            color: AppColors.statusDanger,
          ),
          const SizedBox(height: 8),
          _DangerZoneCard(
            onDelete: () => _showMessage(
              context,
              title: context.tr('Hapus akun'),
              message: context.tr(
                'Penghapusan akun dan data belum tersedia di aplikasi. Tidak ada data yang dihapus.',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showMessage(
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
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.children});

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

class _PrivacyActionRow extends StatelessWidget {
  const _PrivacyActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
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
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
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

class _DangerZoneCard extends StatelessWidget {
  const _DangerZoneCard({required this.onDelete});

  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.statusDanger.withValues(alpha: 0.4),
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.statusDangerBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.statusDanger,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Hapus akun'),
                      style: AppTypography.labelLarge.copyWith(
                        color: AppColors.statusDanger,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      context.tr(
                        'Penghapusan akun, profil, riwayat, dan ulasan secara permanen belum tersedia di aplikasi.',
                      ),
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onDelete,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.statusDanger,
                side: BorderSide(color: AppColors.statusDanger, width: 1.4),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              child: Text(context.tr('Hapus Akun Saya')),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.color});

  final String title;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.labelSmall.copyWith(
          color: color ?? AppColors.primaryAccent,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
