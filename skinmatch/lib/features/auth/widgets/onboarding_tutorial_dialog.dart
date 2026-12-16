import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';

class OnboardingTutorialDialog extends StatefulWidget {
  const OnboardingTutorialDialog({super.key, required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<OnboardingTutorialDialog> createState() =>
      _OnboardingTutorialDialogState();
}

class _OnboardingTutorialDialogState extends State<OnboardingTutorialDialog> {
  int _step = 0;

  static const _steps = [
    (
      title: 'Isi profil kulitmu',
      description:
          'Pilih tipe kulit dan bahan yang ingin dihindari. Hasil scan akan '
          'disesuaikan dengan profilmu.',
      icon: Icons.tune_rounded,
    ),
    (
      title: 'Pindai daftar bahan',
      description:
          'Arahkan kamera ke label komposisi (INCI). Pastikan teks terlihat '
          'jelas atau pilih foto dari galeri.',
      icon: Icons.document_scanner_outlined,
    ),
    (
      title: 'Baca hasilnya',
      description:
          'Lihat apakah produk Cocok atau Tidak Cocok, serta bahan kunci '
          'dan bahan yang perlu diwaspadai. '
          'Simpan produk ke riwayat untuk membandingkannya nanti.',
      icon: Icons.insights_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];

    return Dialog(
      backgroundColor: AppColors.backgroundSoft,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${context.tr('LANGKAH')} ${_step + 1} ${context.tr('DARI')} ${_steps.length}',
                  style: TextStyle(
                    color: AppColors.primaryAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.65,
                  ),
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.tr('Tutup tutorial'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              height: 132,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.statusSafeBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(
                    step.icon,
                    size: 42,
                    color: AppColors.primaryAccent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              context.tr(step.title),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              context.tr(step.description),
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _steps.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: index == _step ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: index == _step
                        ? AppColors.primaryAccent
                        : AppColors.borderLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      backgroundColor: AppColors.statusSafeBg,
                      side: BorderSide.none,
                      foregroundColor: AppColors.primaryAccent,
                    ),
                    child: Text(context.tr('Lewati')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _step < _steps.length - 1
                        ? () => setState(() => _step++)
                        : widget.onComplete,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    child: Text(
                      context.tr(
                        _step < _steps.length - 1 ? 'Lanjut' : 'Mulai Sekarang',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
