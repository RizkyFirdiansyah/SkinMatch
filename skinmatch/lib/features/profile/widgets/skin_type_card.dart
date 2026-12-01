import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../shared/models/skinmatch_models.dart';

/// Custom Radio Card untuk pemilihan tipe kulit
/// Sesuai PRD Section 2B: Single select, clinical description
class SkinTypeCard extends StatelessWidget {
  const SkinTypeCard({
    super.key,
    required this.skinType,
    required this.isSelected,
    required this.onTap,
  });

  final BiologicalSkinType skinType;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.statusSafeBg : AppColors.cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primaryAccent : AppColors.borderLight,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected ? AppColors.cardShadow : null,
        ),
        child: Row(
          children: [
            // Text content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(skinType.label).toUpperCase(),
                    style: AppTypography.labelLarge.copyWith(
                      color: isSelected
                          ? AppColors.primaryAccent
                          : AppColors.textPrimary,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.tr(skinType.description),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Radio indicator
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? AppColors.primarySage
                      : AppColors.borderLight,
                  width: isSelected ? 5 : 2,
                ),
                color: isSelected
                    ? AppColors.primarySage
                    : Colors.transparent,
              ),
              child: isSelected
                  ? const Center(
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: AppColors.textOnDark,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
