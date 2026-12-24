import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';
import '../../../shared/models/skinmatch_models.dart';
import '../../../shared/widgets/shared_widgets.dart';

final profileDetailsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) {
    return ref.watch(apiClientProvider).getProfile();
  },
);

class ProfileDetailsScreen extends ConsumerWidget {
  const ProfileDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileDetailsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      appBar: SkinMatchAppBar(
        title: context.tr('Detail Profil'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(AppRoutes.profile),
        ),
      ),
      body: profile.when(
        data: (data) => _ProfileDetailsContent(profile: data),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _ProfileDetailsError(
          message: error is ApiException && error.statusCode == 401
              ? context.tr('Sesi Anda berakhir. Silakan masuk kembali.')
              : '${context.tr('Profil tidak dapat dimuat')}: $error',
          onRetry: error is ApiException && error.statusCode == 401
              ? () => context.go(AppRoutes.auth)
              : () => ref.invalidate(profileDetailsProvider),
        ),
      ),
    );
  }
}

class _ProfileDetailsContent extends StatelessWidget {
  const _ProfileDetailsContent({required this.profile});

  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final sex = switch (profile['biological_sex']?.toString().toUpperCase()) {
      'FEMALE' => 'Wanita',
      'MALE' => 'Pria',
      _ => '—',
    };
    final ageRange = profile['age_range']?.toString();
    final ageLabel = AppLocalizations.of(context).locale.languageCode == 'en'
        ? 'yrs'
        : 'th';
    final skinType = profile['skin_type']?.toString() ?? '—';
    final skinTypes = BiologicalSkinType.values
        .where((type) => type.code == skinType)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text(
          context.tr('Demografi Klinis'),
          style: AppTypography.headingSmall.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _ReadOnlyDetailsCard(
          rows: [
            _ReadOnlyDetail(
              label: context.tr('Nama Lengkap'),
              value: profile['name']?.toString() ?? '—',
            ),
            _ReadOnlyDetail(
              label: context.tr('ID Pengguna'),
              value: '#SKIN-${profile['user_id'] ?? '—'}',
            ),
            _ReadOnlyDetail(
              label: context.tr('Rentang Usia'),
              value: ageRange == null || ageRange.isEmpty
                  ? '—'
                  : '$ageRange $ageLabel',
            ),
            _ReadOnlyDetail(
              label: context.tr('Jenis Kelamin Biologis'),
              value: context.tr(sex),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          context.tr('Tipe Kulit Biologis'),
          style: AppTypography.headingSmall.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _ReadOnlyDetailsCard(
          rows: [
            _ReadOnlyDetail(
              label: context.tr('Tipe Kulit'),
              value: skinTypes.isEmpty ? '—' : context.tr(skinTypes.first.label),
            ),
          ],
          footer: skinTypes.isEmpty
              ? null
              : Text(
                  context.tr(skinTypes.first.description),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
        ),
      ],
    );
  }
}

class _ReadOnlyDetailsCard extends StatelessWidget {
  const _ReadOnlyDetailsCard({required this.rows, this.footer});

  final List<_ReadOnlyDetail> rows;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            _ReadOnlyDetailRow(detail: rows[index]),
            if (index < rows.length - 1)
              Divider(height: 1, color: AppColors.borderMuted),
          ],
          if (footer != null) ...[
            Divider(height: 1, color: AppColors.borderMuted),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Align(alignment: Alignment.centerLeft, child: footer),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReadOnlyDetail {
  const _ReadOnlyDetail({required this.label, required this.value});

  final String label;
  final String value;
}

class _ReadOnlyDetailRow extends StatelessWidget {
  const _ReadOnlyDetailRow({required this.detail});

  final _ReadOnlyDetail detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              detail.label,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              detail.value,
              textAlign: TextAlign.end,
              style: AppTypography.labelMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileDetailsError extends StatelessWidget {
  const _ProfileDetailsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(context.tr('Coba Lagi')),
            ),
          ],
        ),
      ),
    );
  }
}
