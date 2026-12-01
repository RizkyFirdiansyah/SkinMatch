import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';
import '../../../shared/models/skinmatch_models.dart';
import '../../../shared/widgets/shared_widgets.dart';
import '../widgets/skin_type_card.dart';

/// Formulir onboarding dan edit profil kulit.
class SkinProfileScreen extends ConsumerStatefulWidget {
  const SkinProfileScreen({super.key, this.isSetup = false});

  final bool isSetup;

  @override
  ConsumerState<SkinProfileScreen> createState() => _SkinProfileScreenState();
}

class _SkinProfileScreenState extends ConsumerState<SkinProfileScreen> {
  final _nameController = TextEditingController();
  AgeRange _selectedAge = AgeRange.range25to34;
  BiologicalSex _selectedSex = BiologicalSex.female;
  BiologicalSkinType? _selectedSkinType;
  String _userId = '—';
  bool _isLoading = false;
  bool _isLoadingProfile = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ref.read(apiClientProvider).getProfile();
      if (!mounted) return;
      final age = AgeRange.values.where(
        (value) => value.label == profile['age_range'],
      );
      final sex = BiologicalSex.values.where(
        (value) => value.code == profile['biological_sex']?.toString().toLowerCase(),
      );
      final skinType = BiologicalSkinType.values.where(
        (value) => value.code == profile['skin_type']?.toString().toLowerCase(),
      );
      setState(() {
        _nameController.text = profile['name']?.toString() ?? '';
        _userId = profile['user_id']?.toString() ?? '—';
        if (age.isNotEmpty) _selectedAge = age.first;
        if (sex.isNotEmpty) _selectedSex = sex.first;
        if (skinType.isNotEmpty) _selectedSkinType = skinType.first;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        context.go(AppRoutes.auth);
      } else {
        _showError(error.message);
      }
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showError(context.tr('Nama lengkap tidak boleh kosong.'));
      return;
    }
    if (_selectedSkinType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('Pilih tipe kulit terlebih dahulu')),
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await ref
          .read(apiClientProvider)
          .updateProfile(
            name: name,
            skinType: _selectedSkinType!.code,
            ageRange: _selectedAge.label,
            biologicalSex: _selectedSex.code,
          );
      if (mounted) {
        context.go(widget.isSetup ? AppRoutes.home : AppRoutes.profile);
      }
    } on ApiException catch (error) {
      if (mounted) _showError(error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      appBar: SkinMatchAppBar(
        title: context.tr(widget.isSetup ? 'Profil Kulit' : 'Edit Profil'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrow_left),
          onPressed: () =>
              context.go(widget.isSetup ? AppRoutes.auth : AppRoutes.profile),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Avatar & User ID ───────────────────────────────────────
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _nameController,
                  builder: (context, value, _) {
                    final ageLabel =
                        AppLocalizations.of(context).locale.languageCode ==
                            'en'
                        ? 'yrs'
                        : 'th';
                    return _ProfileHeader(
                      name: value.text,
                      identityLine:
                          '#SKIN-$_userId · ${context.tr(_selectedSex.label)} · '
                          '${_selectedAge.label} $ageLabel',
                      skinType: _selectedSkinType?.label,
                    );
                  },
                ),
                const SizedBox(height: 28),

                // ── Demografi Klinis ───────────────────────────────────────
                _SectionTitle(title: context.tr('Demografi Klinis')),
                const SizedBox(height: 12),

                // Nama Lengkap
                TextField(
                  key: const Key('profile-name-field'),
                  controller: _nameController,
                  enabled: !_isLoadingProfile && !_isLoading,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 100,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('Nama Lengkap'),
                    hintText: context.tr('Masukkan nama lengkap'),
                    prefixIcon: Icon(
                      LucideIcons.user,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    hintStyle: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Rentang Usia
                _PillSelector<AgeRange>(
                  label: context.tr('Rentang Usia'),
                  items: AgeRange.values,
                  selected: _selectedAge,
                  labelOf: (a) => a.label,
                  onSelect: (a) => setState(() => _selectedAge = a),
                ),
                const SizedBox(height: 12),

                // Profil Hormonal
                _PillSelector<BiologicalSex>(
                  label: context.tr('Profil Hormonal'),
                  items: BiologicalSex.values,
                  selected: _selectedSex,
                  labelOf: (s) => context.tr(s.label),
                  onSelect: (s) => setState(() => _selectedSex = s),
                ),
                const SizedBox(height: 28),

                // ── Tipe Kulit ─────────────────────────────────────────────
                _SectionTitle(title: context.tr('Tipe Kulit Biologis')),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Pilih satu tipe yang paling menggambarkan kondisi kulit Anda',
                  ),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),

                ...BiologicalSkinType.values.map((type) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SkinTypeCard(
                      skinType: type,
                      isSelected: _selectedSkinType == type,
                      onTap: () => setState(() => _selectedSkinType = type),
                    ),
                  );
                }),
              ],
            ),
          ),

          // ── Floating CTA ───────────────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: BoxDecoration(
                color: AppColors.backgroundSoft,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: PrimaryButton(
                label: widget.isSetup
                    ? context.tr('Simpan & Terapkan')
                    : context.tr('Simpan Perubahan'),
                onPressed: _isLoadingProfile ? null : _onSave,
                isLoading: _isLoading || _isLoadingProfile,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sub-Widgets ───────────────────────────────────────────────────────────────

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.identityLine,
    required this.skinType,
  });

  final String name;
  final String identityLine;
  final String? skinType;

  @override
  Widget build(BuildContext context) {
    final selectedSkinType = skinType;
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
                    name.trim().isEmpty
                        ? context.tr('Profil Pengguna')
                        : name.trim(),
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
                  if (selectedSkinType != null) ...[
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
                        '${context.tr('Kulit')} ${context.tr(selectedSkinType)}',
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
          ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: AppTypography.headingSmall.copyWith(color: AppColors.textPrimary),
    );
  }
}

class _PillSelector<T> extends StatelessWidget {
  const _PillSelector({
    required this.label,
    required this.items,
    required this.selected,
    required this.labelOf,
    required this.onSelect,
  });

  final String label;
  final List<T> items;
  final T selected;
  final String Function(T) labelOf;
  final void Function(T) onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: items.map((item) {
            final isSelected = item == selected;
            return GestureDetector(
              onTap: () => onSelect(item),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primarySage
                      : AppColors.backgroundClean,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primarySage
                        : AppColors.borderLight,
                  ),
                ),
                child: Text(
                  labelOf(item),
                  style: AppTypography.labelMedium.copyWith(
                    color: isSelected
                        ? AppColors.textOnDark
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
