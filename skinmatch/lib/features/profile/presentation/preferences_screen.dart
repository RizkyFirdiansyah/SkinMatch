import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/preferences/app_preferences.dart';
import '../../../core/routing/app_router.dart';

class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(appPreferencesProvider);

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
        title: Text(context.tr('Preferensi')),
      ),
      body: preferences.when(
        data: (value) => _PreferencesContent(
          language: value.language,
          themeMode: value.themeMode,
          onLanguageChanged: (language) => _savePreference(
            context,
            ref,
            () =>
                ref.read(appPreferencesProvider.notifier).setLanguage(language),
          ),
          onThemeChanged: (themeMode) => _savePreference(
            context,
            ref,
            () => ref
                .read(appPreferencesProvider.notifier)
                .setThemeMode(themeMode),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _PreferencesError(
          message: '${context.tr('Tidak dapat memuat preferensi.')}\n$error',
          onRetry: () => ref.invalidate(appPreferencesProvider),
        ),
      ),
    );
  }

  Future<void> _savePreference(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() save,
  ) async {
    try {
      await save();
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      final detail = error.message;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              detail == null || detail.isEmpty
                  ? context.tr('Tidak dapat menyimpan preferensi.')
                  : '${context.tr('Tidak dapat menyimpan preferensi.')}: $detail',
            ),
          ),
        );
    }
  }
}

class _PreferencesContent extends StatelessWidget {
  const _PreferencesContent({
    required this.language,
    required this.themeMode,
    required this.onLanguageChanged,
    required this.onThemeChanged,
  });

  final AppLanguage language;
  final ThemeMode themeMode;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _SectionTitle(title: context.tr('BAHASA')),
        const SizedBox(height: 8),
        _PreferencesCard(
          children: [
            _PreferenceOption(
              title: context.tr('Indonesia'),
              subtitle: context.tr('Bahasa Indonesia'),
              selected: language == AppLanguage.indonesian,
              onTap: () => onLanguageChanged(AppLanguage.indonesian),
            ),
            _PreferenceOption(
              title: context.tr('English'),
              subtitle: context.tr('English (US)'),
              selected: language == AppLanguage.english,
              onTap: () => onLanguageChanged(AppLanguage.english),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionTitle(title: context.tr('TEMA')),
        const SizedBox(height: 8),
        _PreferencesCard(
          children: [
            _ThemeOption(
              title: context.tr('Terang'),
              subtitle: context.tr('Latar krem, teks gelap'),
              selected: themeMode == ThemeMode.light,
              onTap: () => onThemeChanged(ThemeMode.light),
            ),
            _ThemeOption(
              title: context.tr('Gelap'),
              subtitle: context.tr('Nyaman untuk malam hari'),
              selected: themeMode == ThemeMode.dark,
              onTap: () => onThemeChanged(ThemeMode.dark),
            ),
            _ThemeOption(
              title: context.tr('Ikuti sistem'),
              subtitle: context.tr('Sesuai pengaturan perangkat'),
              selected: themeMode == ThemeMode.system,
              onTap: () => onThemeChanged(ThemeMode.system),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            context.tr('Perubahan langsung diterapkan, tanpa tombol simpan.'),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _PreferencesCard extends StatelessWidget {
  const _PreferencesCard({required this.children});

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

class _PreferenceOption extends StatelessWidget {
  const _PreferenceOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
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
                    const SizedBox(height: 2),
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
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected
                    ? AppColors.primaryAccent
                    : AppColors.textTertiary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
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
                    const SizedBox(height: 2),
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
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected
                    ? AppColors.primaryAccent
                    : AppColors.textTertiary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: AppTypography.labelSmall.copyWith(
          color: AppColors.primaryAccent,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _PreferencesError extends StatelessWidget {
  const _PreferencesError({required this.message, required this.onRetry});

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
      ),
    );
  }
}
