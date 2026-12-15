import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/constants/verdict_style.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';
import '../../../shared/models/skinmatch_models.dart';
import '../../../shared/widgets/product_image.dart';
import '../widgets/ingredient_status_card.dart';

// ── Result Screen ─────────────────────────────────────────────────────────────

/// /analysis/:id — Scan Analysis Result Screen
/// Sesuai PRD Section 2D: suitability verdict, ingredient breakdown tabs, warnings
class ResultScreen extends ConsumerStatefulWidget {
  const ResultScreen({super.key, required this.scanId});
  final String scanId;

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _toggleSaved(ScanAnalysisResult result, bool isSaved) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final api = ref.read(apiClientProvider);
      if (isSaved) {
        await api.removeSavedProduct(result.scanId);
      } else {
        await api.saveProduct(result.scanId);
      }
      if (!mounted) return;
      ref.invalidate(savedProductsProvider);
      ref.invalidate(scanHistoryProvider);
      ref.invalidate(scanDetailProvider(result.scanId));
      await ref.read(scanDetailProvider(result.scanId).future);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                isSaved
                    ? 'Produk dihapus dari simpanan.'
                    : 'Produk berhasil disimpan.',
              ),
            ),
          ),
        );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(scanDetailProvider(widget.scanId));
    return result.when(
      data: (value) => _buildResult(context, value),
      loading: () => const _AnalyzingView(),
      error: (error, _) {
        // Gambar tanpa daftar bahan bukan kegagalan sistem: tawarkan pindai
        // ulang, bukan "Coba Lagi" yang akan mem-poll hasil yang sama.
        final isInvalid = error is ScanInvalidException;
        final message = error is ScanProcessingException
            ? 'Analisis masih berjalan. Silakan tunggu sebentar.'
            : error.toString();
        return Scaffold(
          backgroundColor: AppColors.backgroundSoft,
          appBar: AppBar(
            title: Text(context.tr('Hasil Analisis')),
            leading: IconButton(
              icon: const Icon(LucideIcons.arrow_left),
              onPressed: () => context.pop(),
            ),
          ),
          body: Center(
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
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: isInvalid
                        ? () => context.pop()
                        : () => ref.invalidate(
                            scanDetailProvider(widget.scanId),
                          ),
                    child: Text(
                      context.tr(isInvalid ? 'Pindai Ulang' : 'Coba Lagi'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildResult(BuildContext context, ScanAnalysisResult result) {
    final isSaved = result.isSaved;
    final heroIngredients = result.ingredients
        .where((i) => i.category == IngredientSafetyCategory.hero)
        .toList();
    final warningIngredients = result.ingredients
        .where(
          (i) =>
              i.category == IngredientSafetyCategory.warning ||
              i.category == IngredientSafetyCategory.irritant,
        )
        .toList();

    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // ── Product Hero SliverAppBar ────────────────────────────────
              _ProductHeroAppBar(result: result),

              // Kartu kecocokan menumpuk setengah tinggi di atas tepi bawah
              // hero hijau, tanpa meninggalkan celah di bawahnya.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _HalfOverlap(
                    child: _SuitabilityCard(result: result),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Key Warning Card ─────────────────────────────────
                      if (result.keyWarning != null) ...[
                        _KeyWarningCard(warning: result.keyWarning!),
                        const SizedBox(height: 16),
                      ],

                      // ── Ingredients Section ──────────────────────────────
                      Text(
                        context.tr('Komposisi INCI'),
                        style: AppTypography.headingSmall.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),

              // ── Ingredient Tab Bar ────────────────────────────────────────
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabBarDelegate(
                  child: _IngredientTabBar(
                    controller: _tabController,
                    totalCount: result.ingredients.length,
                    heroCount: heroIngredients.length,
                    warningCount: warningIngredients.length,
                  ),
                ),
              ),

              // ── Ingredient List ───────────────────────────────────────────
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
                  child: _IngredientTabView(
                    controller: _tabController,
                    result: result,
                    heroIngredients: heroIngredients,
                    warningIngredients: warningIngredients,
                  ),
                ),
              ),
            ],
          ),

          // ── Floating Bottom Actions ────────────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              decoration: BoxDecoration(
                color: AppColors.cardSurface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.go(
                        result.fromCatalog
                            ? AppRoutes.productSearch
                            : AppRoutes.scan,
                      ),
                      icon: Icon(
                        result.fromCatalog
                            ? LucideIcons.search
                            : LucideIcons.scan_line,
                        size: 16,
                      ),
                      label: Text(
                        context.tr(
                          result.fromCatalog
                              ? 'Cari Produk Lain'
                              : 'Pindai Lain',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('analysis-save-product-button'),
                      onPressed: _isSaving
                          ? null
                          : () => _toggleSaved(result, isSaved),
                      icon: Icon(
                        isSaved ? LucideIcons.heart : LucideIcons.heart_off,
                        size: 16,
                      ),
                      label: Text(
                        context.tr(
                          _isSaving
                              ? 'Menyimpan...'
                              : isSaved
                              ? 'Tersimpan'
                              : 'Simpan',
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSaved
                            ? AppColors.statusSafeBg
                            : AppColors.primarySage,
                        foregroundColor: isSaved
                            ? AppColors.primaryAccent
                            : AppColors.textOnDark,
                      ),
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
}

// ── Analyzing View ───────────────────────────────────────────────────────────

/// Ditampilkan selama backend menyelesaikan OCR.
///
/// `POST /api/scans` sudah membalas sebelum analisis selesai, jadi layar ini
/// muncul segera setelah kamera. Tanpa penjelasan, pengguna bisa mengira
/// aplikasi menggantung.
class _AnalyzingView extends StatelessWidget {
  const _AnalyzingView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      appBar: AppBar(
        title: const Text('Hasil Pindai'),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrow_left),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppColors.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    color: AppColors.primarySage,
                    strokeWidth: 3,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Menganalisis komposisi INCI...',
                  textAlign: TextAlign.center,
                  style: AppTypography.headingSmall.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'AI Vision OCR sedang membaca teks pada label. '
                  'Proses ini biasanya hanya butuh beberapa detik.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── SliverAppBar Delegate ─────────────────────────────────────────────────────

class _ProductHeroAppBar extends StatelessWidget {
  const _ProductHeroAppBar({required this.result});
  final ScanAnalysisResult result;

  @override
  Widget build(BuildContext context) {
    final statusColor = VerdictStyle.onDarkForeground(result.verdict);
    final statusBg = VerdictStyle.onDarkBackground(result.verdict);

    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      backgroundColor: AppColors.backgroundSoft,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(LucideIcons.arrow_left, color: Colors.white),
        onPressed: () => context.pop(),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: LayoutBuilder(
          builder: (context, constraints) {
            // Header hanya dirender saat ruang cukup. Saat app bar mengecil,
            // konten disembunyikan agar tidak overflow di belakang toolbar.
            final showHeader = constraints.maxHeight >= 212;

            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: showHeader
                        ? AppColors.backgroundSoft
                        : AppColors.primaryDark,
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.primaryDark, Color(0xFF2D5440)],
                      ),
                    ),
                  ),
                ),
                if (showHeader)
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 48, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ProductImage(
                                imageUrl: result.imageUrl,
                                width: 36,
                                height: 36,
                                borderRadius: BorderRadius.circular(10),
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.12,
                                ),
                                foregroundColor: Colors.white,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  result.brand,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.badgeText.copyWith(
                                    color: AppColors.primaryAccent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                result.timestamp,
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            result.productName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.headingMedium.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.statusSafeBg.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.statusSafe.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  result.fromCatalog
                                      ? context.tr('Komposisi Katalog')
                                      : context.tr('INCI Terverifikasi'),
                                  style: AppTypography.badgeText.copyWith(
                                    color: AppColors.primaryAccent,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: statusColor.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Text(
                                  context.tr(result.verdict.label).toUpperCase(),
                                  style: AppTypography.badgeText.copyWith(
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ── Suitability Card ──────────────────────────────────────────────────────────

/// Menggambar anak setengah tinggi di atas kotak layout-nya sendiri, sehingga
/// kartu menumpuk 50% ke area sebelumnya tanpa meninggalkan celah di bawah.
class _HalfOverlap extends SingleChildRenderObjectWidget {
  const _HalfOverlap({required super.child});

  @override
  _RenderHalfOverlap createRenderObject(BuildContext context) =>
      _RenderHalfOverlap();
}

class _RenderHalfOverlap extends RenderProxyBox {
  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(child.size.width, child.size.height / 2),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    context.paintChild(child, offset + Offset(0, -child.size.height / 2));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return child.hitTest(
      result,
      position: position + Offset(0, child.size.height / 2),
    );
  }
}

class _SuitabilityCard extends StatelessWidget {
  const _SuitabilityCard({required this.result});
  final ScanAnalysisResult result;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(result.verdict.label),
            key: const Key('analysis-suitability-title'),
            style: AppTypography.displayLarge.copyWith(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: VerdictStyle.foreground(result.verdict),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            result.routineRecommendation,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Key Warning Card ──────────────────────────────────────────────────────────

class _KeyWarningCard extends StatelessWidget {
  const _KeyWarningCard({required this.warning});
  final String warning;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.statusWarningBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.statusWarning.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            LucideIcons.triangle_alert,
            size: 18,
            color: AppColors.statusWarningDark,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              warning,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.statusWarningDark,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Ingredient Tab Bar ────────────────────────────────────────────────────────

class _IngredientTabBar extends StatelessWidget {
  const _IngredientTabBar({
    required this.controller,
    required this.totalCount,
    required this.heroCount,
    required this.warningCount,
  });

  final TabController controller;
  final int totalCount;
  final int heroCount;
  final int warningCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.backgroundSoft,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.backgroundClean,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TabBar(
          controller: controller,
          labelStyle: AppTypography.labelMedium,
          unselectedLabelStyle: AppTypography.labelMedium,
          labelColor: AppColors.primaryAccent,
          unselectedLabelColor: AppColors.textSecondary,
          indicator: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(10),
            boxShadow: AppColors.cardShadow,
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          padding: const EdgeInsets.all(4),
          tabs: [
            Tab(text: '${context.tr('Semua')} ($totalCount)'),
            Tab(text: '${context.tr('Kunci')} ($heroCount)'),
            Tab(text: '${context.tr('Perhatian')} ($warningCount)'),
          ],
        ),
      ),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  const _TabBarDelegate({required this.child});
  final Widget child;

  @override
  double get minExtent => 56;
  @override
  double get maxExtent => 56;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => child;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) =>
      true;
}

// ── Ingredient Tab View ───────────────────────────────────────────────────────

class _IngredientTabView extends StatelessWidget {
  const _IngredientTabView({
    required this.controller,
    required this.result,
    required this.heroIngredients,
    required this.warningIngredients,
  });

  final TabController controller;
  final ScanAnalysisResult result;
  final List<IngredientItem> heroIngredients;
  final List<IngredientItem> warningIngredients;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final ingredients = switch (controller.index) {
          1 => heroIngredients,
          2 => warningIngredients,
          _ => result.ingredients,
        };

        return Column(
          children: ingredients
              .map(
                (i) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: IngredientStatusCard(ingredient: i),
                ),
              )
              .toList(),
        );
      },
    );
  }
}
