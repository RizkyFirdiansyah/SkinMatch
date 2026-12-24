import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';

class PrivacyDataScreen extends ConsumerStatefulWidget {
  const PrivacyDataScreen({super.key});

  @override
  ConsumerState<PrivacyDataScreen> createState() => _PrivacyDataScreenState();
}

class _PrivacyDataScreenState extends ConsumerState<PrivacyDataScreen> {
  bool _isDeletingHistory = false;
  bool _isDeletingAccount = false;

  @override
  Widget build(BuildContext context) {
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
                    'SkinMatch menyimpan data profil kulit, riwayat pemindaian, ulasan, dan produk tersimpan pada akun Anda. Anda dapat menghapus riwayat scan yang tidak disimpan atau menghapus akun beserta seluruh datanya melalui halaman ini.',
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
                  error: (_, _) =>
                      context.tr('Riwayat scan tidak dapat dimuat'),
                ),
                onTap: _isDeletingHistory ? null : _confirmDeleteHistory,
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
            isDeleting: _isDeletingAccount,
            onDelete: _isDeletingAccount ? null : _confirmDeleteAccount,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteHistory() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Hapus riwayat scan?')),
        content: Text(
          context.tr(
            'Riwayat scan yang tidak disimpan akan dihapus permanen beserta ulasannya. Produk tersimpan dan analisis katalog akan tetap ada.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.tr('Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr('Hapus riwayat')),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _isDeletingHistory = true);
    try {
      final result = await ref.read(apiClientProvider).deleteScanHistory();
      ref
        ..invalidate(scanHistoryProvider)
        ..invalidate(savedProductsProvider);
      if (!mounted) return;

      final message = result.imageCleanupFailures == 0
          ? '${context.tr('Riwayat berhasil dihapus')}. '
                '${result.deletedScans} ${context.tr('scan dihapus')}; '
                '${result.retainedSavedScans} ${context.tr('produk tersimpan dipertahankan')}.'
          : context.tr(
              'Riwayat dihapus, tetapi sebagian gambar gagal dibersihkan. Hubungi dukungan.',
            );
      _showSnackbar(context, message);
    } on ApiException catch (error) {
      if (mounted) _showSnackbar(context, error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        _showSnackbar(
          context,
          error.message ??
              context.tr('Tidak dapat mengakses penyimpanan aman.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeletingHistory = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => const _DeleteAccountDialog(),
    );
    if (password == null || !mounted) return;

    setState(() => _isDeletingAccount = true);
    try {
      final cleanupFailures = await ref
          .read(apiClientProvider)
          .deleteAccount(password: password);
      ref
        ..invalidate(scanHistoryProvider)
        ..invalidate(savedProductsProvider);
      if (!mounted) return;

      context.go(AppRoutes.auth);
      final message = cleanupFailures == 0
          ? context.tr('Akun dan semua data berhasil dihapus.')
          : context.tr(
              'Akun dihapus, tetapi sebagian gambar gagal dibersihkan. Hubungi dukungan.',
            );
      _showSnackbar(context, message);
    } on ApiException catch (error) {
      if (mounted) _showSnackbar(context, error.message);
    } on PlatformException catch (error) {
      if (mounted) {
        _showSnackbar(
          context,
          error.message ??
              context.tr('Tidak dapat mengakses penyimpanan aman.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  void _showSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
  final VoidCallback? onTap;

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
  const _DangerZoneCard({required this.isDeleting, required this.onDelete});

  final bool isDeleting;
  final VoidCallback? onDelete;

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
                        'Hapus permanen akun, profil, riwayat, ulasan, dan produk tersimpan.',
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
              child: Text(
                context.tr(
                  isDeleting ? 'Menghapus akun...' : 'Hapus Akun Saya',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('Hapus akun secara permanen?')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(
                'Akun, profil, semua riwayat scan, ulasan, dan produk tersimpan akan dihapus. Tindakan ini tidak dapat dibatalkan. Masukkan kata sandi untuk melanjutkan.',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.tr('Kata sandi'),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (value) {
                if (value.isNotEmpty) {
                  Navigator.of(context).pop(value);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('Batal')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.statusDanger,
          ),
          onPressed: _passwordController.text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_passwordController.text),
          child: Text(context.tr('Hapus akun')),
        ),
      ],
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
