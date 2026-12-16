import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';
import '../../../shared/models/skinmatch_models.dart';

final profileOverviewProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
      return ref.watch(apiClientProvider).getProfile();
    });

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileOverviewProvider);
    final history = ref.watch(scanHistoryProvider);
    final savedProducts = ref.watch(savedProductsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(
              context.tr('Profil'),
              style: AppTypography.headingLarge.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            profile.when(
              data: (data) => _buildProfileContent(
                context,
                ref,
                data,
                history.asData?.value.length,
                savedProducts.asData?.value.length,
              ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => _ProfileLoadError(
                message: error is ApiException && error.statusCode == 401
                    ? context.tr('Sesi Anda berakhir. Silakan masuk kembali.')
                    : '${context.tr('Profil tidak dapat dimuat')}: $error',
                onRetry: error is ApiException && error.statusCode == 401
                    ? () => context.go(AppRoutes.auth)
                    : () => ref.invalidate(profileOverviewProvider),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileContent(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> profile,
    int? scanCount,
    int? savedCount,
  ) {
    final name = profile['name']?.toString().trim() ?? '';
    final skinType =
        biologicalSkinTypeFromCode(profile['skin_type']?.toString())?.label ??
        profile['skin_type']?.toString() ??
        '';
    final userId = profile['user_id']?.toString() ?? '—';
    final sex = biologicalSexFromCode(
      profile['biological_sex']?.toString(),
    )?.label;
    final ageRange = profile['age_range']?.toString();
    final demographic = [
      if (sex != null) context.tr(sex),
      if (ageRange?.isNotEmpty == true)
        '$ageRange${AppLocalizations.of(context).locale.languageCode == 'en' ? ' yrs' : ' th'}',
    ].join(' · ');
    final identityLine = [
      '#SKIN-$userId',
      if (demographic.isNotEmpty) demographic,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ProfileIdentityCard(
          name: name.isEmpty ? context.tr('Pengguna SkinMatch') : name,
          identityLine: identityLine,
          skinType: skinType,
          onRetakeQuestionnaire: () =>
              context.go(AppRoutes.profileQuestionnaire),
          onOpenDetails: () => context.go(AppRoutes.profileDetails),
        ),
        const SizedBox(height: 18),
        _ProfileSectionLabel(title: context.tr('AKTIVITAS')),
        const SizedBox(height: 8),
        _ProfileMenuCard(
          children: [
            _ProfileMenuRow(
              icon: Icons.history_rounded,
              title: context.tr('Riwayat & Ulasan'),
              subtitle: scanCount == null
                  ? context.tr('Lihat produk yang dipindai')
                  : AppLocalizations.of(context).locale.languageCode == 'en'
                  ? '$scanCount ${context.tr('produk dipindai')}'
                  : '$scanCount produk dipindai',
              count: scanCount?.toString(),
              onTap: () => context.go(AppRoutes.history),
            ),
            _ProfileMenuRow(
              icon: Icons.bookmark_border_rounded,
              title: context.tr('Disimpan'),
              subtitle: context.tr('Daftar produk yang Anda simpan'),
              count: savedCount?.toString(),
              onTap: () => context.push(AppRoutes.savedProducts),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _ProfileSectionLabel(title: context.tr('PENGATURAN')),
        const SizedBox(height: 8),
        _ProfileMenuCard(
          children: [
            _ProfileMenuRow(
              icon: Icons.tune_rounded,
              title: context.tr('Preferensi'),
              subtitle: context.tr('Bahasa dan tema'),
              onTap: () => context.push(AppRoutes.preferences),
            ),
            _ProfileMenuRow(
              icon: Icons.shield_outlined,
              title: context.tr('Privasi & Data'),
              subtitle: context.tr('Pengelolaan privasi dan data'),
              onTap: () => context.push(AppRoutes.privacyData),
            ),
            _ProfileMenuRow(
              icon: Icons.help_outline_rounded,
              title: context.tr('Bantuan & Tentang'),
              subtitle: context.tr('Bantuan, panduan, dan informasi aplikasi'),
              onTap: () => context.push(AppRoutes.helpAbout),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(context.tr('Keluar')),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.statusDanger,
              backgroundColor: AppColors.cardSurface,
              side: const BorderSide(color: Color(0xFFFECACA)),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              textStyle: AppTypography.labelLarge.copyWith(
                color: AppColors.statusDanger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            context.tr('SkinMatch v1.0.0'),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textTertiary,
              fontSize: 10,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Konfirmasi keluar')),
        content: Text(
          context.tr('Apakah Anda yakin ingin keluar dari akun ini?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.tr('Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr('Keluar')),
          ),
        ],
      ),
    );
    if (shouldLogout != true || !context.mounted) return;

    try {
      await ref.read(apiClientProvider).logout();
      ref.invalidate(scanHistoryProvider);
      if (context.mounted) context.go(AppRoutes.auth);
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      final message = error.message;
      _showMessage(
        context,
        message == null || message.isEmpty
            ? context.tr('Tidak dapat keluar dari akun. Coba lagi.')
            : '${context.tr('Tidak dapat keluar dari akun')}: $message',
      );
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ProfileIdentityCard extends StatelessWidget {
  const _ProfileIdentityCard({
    required this.name,
    required this.identityLine,
    required this.skinType,
    required this.onRetakeQuestionnaire,
    required this.onOpenDetails,
  });

  final String name;
  final String identityLine;
  final String skinType;
  final VoidCallback onRetakeQuestionnaire;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          InkWell(
            key: const Key('profile-identity-details'),
            onTap: onOpenDetails,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primaryAccent.withValues(alpha: 0.55),
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      backgroundColor: AppColors.statusSafeBg,
                      child: Text(
                        initials.isEmpty ? 'U' : initials,
                        style: AppTypography.headingMedium.copyWith(
                          color: AppColors.primaryAccent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          identityLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                        if (skinType.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.statusSafeBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${context.tr('Kulit')} ${context.tr(skinType)}',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.primaryAccent,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: OutlinedButton.icon(
              onPressed: onRetakeQuestionnaire,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(context.tr('Ulangi Kuesioner')),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryAccent,
                side: BorderSide(color: AppColors.primaryAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                textStyle: AppTypography.labelMedium.copyWith(
                  color: AppColors.primaryAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSectionLabel extends StatelessWidget {
  const _ProfileSectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: AppTypography.labelSmall.copyWith(
          color: AppColors.primaryAccent,
          fontSize: 10,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _ProfileMenuCard extends StatelessWidget {
  const _ProfileMenuCard({required this.children});

  final List<_ProfileMenuRow> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            children[index],
            if (index < children.length - 1)
              Divider(height: 1, indent: 52, color: AppColors.borderMuted),
          ],
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.statusSafeBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: AppColors.primaryAccent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.statusSafeBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  count!,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.primaryAccent,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileLoadError extends StatelessWidget {
  const _ProfileLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 8),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: onRetry,
            child: Text(context.tr('Coba Lagi')),
          ),
        ],
      ),
    );
  }
}
