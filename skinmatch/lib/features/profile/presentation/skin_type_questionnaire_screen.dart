import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';
import '../../../shared/models/skinmatch_models.dart';

class SkinTypeQuestionnaireScreen extends ConsumerStatefulWidget {
  const SkinTypeQuestionnaireScreen({
    super.key,
    this.returnToProfile = false,
    this.initialName,
    this.initialAgeRange,
    this.initialBiologicalSex,
  });

  final bool returnToProfile;
  final String? initialName;
  final String? initialAgeRange;
  final String? initialBiologicalSex;

  @override
  ConsumerState<SkinTypeQuestionnaireScreen> createState() =>
      _SkinTypeQuestionnaireScreenState();
}

class _SkinTypeQuestionnaireScreenState
    extends ConsumerState<SkinTypeQuestionnaireScreen> {
  final List<BiologicalSkinType?> _answers = List.filled(
    _questions.length,
    null,
  );
  int _questionIndex = 0;
  bool _showResult = false;
  bool _isSaving = false;

  Map<BiologicalSkinType, int> get _scores => {
    for (final type in BiologicalSkinType.values)
      type: _answers.where((answer) => answer == type).length,
  };

  BiologicalSkinType get _result {
    final scores = _scores;
    final highestScore = scores.values.reduce((a, b) => a > b ? a : b);
    final tiedTypes = scores.entries
        .where((entry) => entry.value == highestScore)
        .map((entry) => entry.key)
        .toSet();

    // The earliest answer breaks ties, prioritizing the first skin observation.
    return _answers.firstWhere(
      (answer) => answer != null && tiedTypes.contains(answer),
    )!;
  }

  void _continue() {
    if (_answers[_questionIndex] == null) return;
    if (_questionIndex == _questions.length - 1) {
      setState(() => _showResult = true);
    } else {
      setState(() => _questionIndex++);
    }
  }

  Future<void> _saveResult() async {
    if (!widget.returnToProfile &&
        (widget.initialName == null ||
            widget.initialAgeRange == null ||
            widget.initialBiologicalSex == null)) {
      context.go(AppRoutes.profileSetup);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final api = ref.read(apiClientProvider);
      if (widget.returnToProfile) {
        await api.updateSkinType(skinType: _result.label.toLowerCase());
      } else {
        await api.completeProfileSetup(
          name: widget.initialName!,
          ageRange: widget.initialAgeRange!,
          biologicalSex: widget.initialBiologicalSex!,
          skinType: _result.label.toLowerCase(),
        );
      }
      if (mounted) {
        context.go(widget.returnToProfile ? AppRoutes.profile : AppRoutes.home);
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _restart() {
    setState(() {
      for (var index = 0; index < _answers.length; index++) {
        _answers[index] = null;
      }
      _questionIndex = 0;
      _showResult = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('Kuesioner Tipe Kulit'),
                      style: AppTypography.labelLarge.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (widget.returnToProfile)
                    TextButton(
                      onPressed: () => context.go(AppRoutes.profile),
                      child: Text(context.tr('Kembali ke Profil')),
                    ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _showResult ? _buildResult() : _buildQuestion(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestion() {
    final question = _questions[_questionIndex];

    return Column(
      key: const ValueKey('questionnaire-question'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'PERTANYAAN ${_questionIndex + 1} DARI ${_questions.length}',
                  ),
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.primaryAccent,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: List.generate(_questions.length, (index) {
                    final isComplete = index <= _questionIndex;
                    return Expanded(
                      child: Container(
                        height: 4,
                        margin: EdgeInsets.only(
                          right: index == _questions.length - 1 ? 0 : 5,
                        ),
                        decoration: BoxDecoration(
                          color: isComplete
                              ? AppColors.primarySage
                              : AppColors.borderLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
                Text(
                  context.tr(question.prompt),
                  style: AppTypography.headingSmall.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('Pilih satu jawaban yang paling sesuai.'),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                ...question.options.map((option) {
                  final isSelected = _answers[_questionIndex] == option.type;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AnswerCard(
                      key: Key(
                        'question-option-$_questionIndex-${option.type.code}',
                      ),
                      text: context.tr(option.label),
                      isSelected: isSelected,
                      onTap: () => setState(
                        () => _answers[_questionIndex] = option.type,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Row(
            children: [
              if (_questionIndex > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _questionIndex--),
                    child: Text(context.tr('Kembali')),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: _questionIndex == 0 ? 1 : 2,
                child: FilledButton(
                  onPressed: _answers[_questionIndex] == null
                      ? null
                      : _continue,
                  child: Text(
                    context.tr(
                      _questionIndex == _questions.length - 1
                          ? 'Lihat hasil'
                          : 'Lanjut',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResult() {
    final result = _result;
    final scores = _scores;

    return Column(
      key: const ValueKey('questionnaire-result'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.statusSafeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    Icons.check,
                    color: AppColors.primaryAccent,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('Tipe kulitmu'),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(result.label),
                  style: AppTypography.headingLarge.copyWith(
                    color: AppColors.primaryAccent,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr(result.description),
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: AppColors.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('Kecocokan jawabanmu'),
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...BiologicalSkinType.values.map(
                        (type) => _ScoreRow(
                          label: context.tr(type.label),
                          score: scores[type]!,
                          total: _questions.length,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.statusWarningBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    context.tr(
                      'Hasil ini perkiraan dari jawabanmu, bukan diagnosis medis.',
                    ),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.statusWarningDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: _isSaving ? null : _saveResult,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(context.tr('Simpan ke Profil')),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isSaving ? null : _restart,
                child: Text(context.tr('Ulangi Kuesioner')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    super.key,
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.statusSafeBg : AppColors.cardSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryAccent
                  : AppColors.borderLight,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
                color: isSelected
                    ? AppColors.primaryAccent
                    : AppColors.borderLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.label,
    required this.score,
    required this.total,
  });

  final String label;
  final int score;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: score / total,
                minHeight: 6,
                backgroundColor: AppColors.borderLight,
                color: score > 0
                    ? AppColors.primaryAccent
                    : AppColors.borderLight,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$score/$total',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkinQuestion {
  const _SkinQuestion({required this.prompt, required this.options});

  final String prompt;
  final List<_SkinQuestionOption> options;
}

class _SkinQuestionOption {
  const _SkinQuestionOption({required this.label, required this.type});

  final String label;
  final BiologicalSkinType type;
}

const _questions = <_SkinQuestion>[
  _SkinQuestion(
    prompt: 'Setelah cuci muka dan tanpa produk, 30 menit kemudian kulitmu terasa...',
    options: [
      _SkinQuestionOption(
        label: 'Nyaman, tidak kering dan tidak berminyak',
        type: BiologicalSkinType.normal,
      ),
      _SkinQuestionOption(
        label: 'Kencang dan terasa kering',
        type: BiologicalSkinType.dry,
      ),
      _SkinQuestionOption(
        label: 'Mengilap dan berminyak',
        type: BiologicalSkinType.oily,
      ),
      _SkinQuestionOption(
        label: 'Perih atau tampak kemerahan',
        type: BiologicalSkinType.sensitive,
      ),
    ],
  ),
  _SkinQuestion(
    prompt: 'Menjelang siang, bagaimana kondisi kulit wajahmu?',
    options: [
      _SkinQuestionOption(
        label: 'Terasa nyaman dan tidak terlalu mengilap',
        type: BiologicalSkinType.normal,
      ),
      _SkinQuestionOption(
        label: 'Terasa kering atau ada bagian yang mengelupas',
        type: BiologicalSkinType.dry,
      ),
      _SkinQuestionOption(
        label: 'Mengilap, terutama di dahi, hidung, dan dagu',
        type: BiologicalSkinType.oily,
      ),
      _SkinQuestionOption(
        label: 'Mudah terasa gatal, perih, atau memerah',
        type: BiologicalSkinType.sensitive,
      ),
    ],
  ),
  _SkinQuestion(
    prompt: 'Bagaimana kondisi kulit di area pipi?',
    options: [
      _SkinQuestionOption(
        label: 'Terasa seimbang dan nyaman',
        type: BiologicalSkinType.normal,
      ),
      _SkinQuestionOption(
        label: 'Sering terasa kasar, kencang, atau bersisik',
        type: BiologicalSkinType.dry,
      ),
      _SkinQuestionOption(
        label: 'Sering tampak mengilap atau berminyak',
        type: BiologicalSkinType.oily,
      ),
      _SkinQuestionOption(
        label: 'Mudah memerah atau terasa tidak nyaman',
        type: BiologicalSkinType.sensitive,
      ),
    ],
  ),
  _SkinQuestion(
    prompt: 'Bagaimana tampilan pori dan minyak di wajahmu?',
    options: [
      _SkinQuestionOption(
        label: 'Pori tidak terlalu terlihat dan minyak seimbang',
        type: BiologicalSkinType.normal,
      ),
      _SkinQuestionOption(
        label: 'Kulit terasa kering dan tampak kusam',
        type: BiologicalSkinType.dry,
      ),
      _SkinQuestionOption(
        label: 'Pori terlihat jelas dan wajah cepat berminyak',
        type: BiologicalSkinType.oily,
      ),
      _SkinQuestionOption(
        label: 'Kulit mudah bereaksi dan tampak kemerahan',
        type: BiologicalSkinType.sensitive,
      ),
    ],
  ),
  _SkinQuestion(
    prompt: 'Bagaimana reaksi kulitmu saat mencoba produk baru?',
    options: [
      _SkinQuestionOption(
        label: 'Biasanya cocok, tidak ada keluhan',
        type: BiologicalSkinType.normal,
      ),
      _SkinQuestionOption(
        label: 'Terasa lebih kering atau mengelupas',
        type: BiologicalSkinType.dry,
      ),
      _SkinQuestionOption(
        label: 'Muncul jerawat atau komedo baru',
        type: BiologicalSkinType.oily,
      ),
      _SkinQuestionOption(
        label: 'Mudah merah, perih, atau gatal',
        type: BiologicalSkinType.sensitive,
      ),
    ],
  ),
  _SkinQuestion(
    prompt: 'Seberapa sering kulitmu terasa kencang atau bereaksi?',
    options: [
      _SkinQuestionOption(
        label: 'Jarang; kulit biasanya terasa nyaman',
        type: BiologicalSkinType.normal,
      ),
      _SkinQuestionOption(
        label: 'Sering terasa kencang dan kurang lembap',
        type: BiologicalSkinType.dry,
      ),
      _SkinQuestionOption(
        label: 'Lebih sering berminyak daripada terasa kering',
        type: BiologicalSkinType.oily,
      ),
      _SkinQuestionOption(
        label: 'Sering perih, gatal, atau kemerahan',
        type: BiologicalSkinType.sensitive,
      ),
    ],
  ),
];
