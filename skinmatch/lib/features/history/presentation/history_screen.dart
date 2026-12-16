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
import '../widgets/history_list_item.dart';
import '../widgets/review_form_sheet.dart';

// ── History Filter ─────────────────────────────────────────────────────────────
enum HistoryFilter { all, cocok, tidakCocok }

final historyFilterProvider = StateProvider<HistoryFilter>(
  (ref) => HistoryFilter.all,
);

// ── History Screen ─────────────────────────────────────────────────────────────

/// /history — Riwayat & Review Produk
/// Sesuai PRD Section 2E: Search, filter chips, stats card, multi-state cards
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  static const int _pageSize = 10;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final Map<String, int> _quickRatings = {};
  String? _reviewMessage;
  int _visibleCount = _pageSize;
  int _lastItemCount = 0;
  bool _fillScheduled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onHistoryScroll);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController
      ..removeListener(_onHistoryScroll)
      ..dispose();
    super.dispose();
  }

  void _resetBatch() {
    _visibleCount = _pageSize;
  }

  void _selectFilter(HistoryFilter filter) {
    ref.read(historyFilterProvider.notifier).state = filter;
    setState(_resetBatch);
  }

  void _loadMoreHistory(int total) {
    if (_visibleCount >= total) return;
    final next = _visibleCount + _pageSize;
    setState(() => _visibleCount = next > total ? total : next);
  }

  void _onHistoryScroll() {
    if (!_scrollController.hasClients ||
        _scrollController.position.extentAfter > 200 ||
        _visibleCount >= _lastItemCount) {
      return;
    }
    _loadMoreHistory(_lastItemCount);
  }

  /// Menambah batch bila daftar belum memenuhi layar, supaya pengguna tidak
  /// terjebak pada 10 kartu pertama saat layar tinggi.
  void _scheduleFillViewport() {
    if (_fillScheduled || _visibleCount >= _lastItemCount) return;
    _fillScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fillScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      if (_scrollController.position.extentAfter < 200 &&
          _visibleCount < _lastItemCount) {
        _loadMoreHistory(_lastItemCount);
      }
    });
  }

  List<ProductHistoryItem> _filterItems(
    List<ProductHistoryItem> items,
    HistoryFilter filter,
    String query,
  ) {
    var filtered = items.where((item) {
      if (query.isEmpty) return true;
      return item.scanResult.productName.toLowerCase().contains(
            query.toLowerCase(),
          ) ||
          item.scanResult.brand.toLowerCase().contains(query.toLowerCase());
    }).toList();

    return switch (filter) {
      HistoryFilter.cocok =>
        filtered.where((i) => i.scanResult.verdict.isSuitable).toList(),
      HistoryFilter.tidakCocok =>
        filtered.where((i) => !i.scanResult.verdict.isSuitable).toList(),
      HistoryFilter.all => filtered,
    };
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(scanHistoryProvider);
    return history.when(
      data: (items) => _buildHistory(context, items),
      loading: () => Scaffold(
        backgroundColor: AppColors.backgroundSoft,
        appBar: _buildHistoryAppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        backgroundColor: AppColors.backgroundSoft,
        appBar: _buildHistoryAppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${context.tr('Riwayat tidak dapat dimuat')}: $error',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.invalidate(scanHistoryProvider),
                  child: Text(context.tr('Coba Lagi')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  SkinMatchAppBar _buildHistoryAppBar({
    String? subtitle,
    List<Widget>? actions,
  }) {
    return SkinMatchAppBar(
      title: context.tr('Riwayat Pindai'),
      subtitle: subtitle,
      leading: IconButton(
        tooltip: context.tr('Kembali'),
        icon: const Icon(LucideIcons.arrow_left),
        onPressed: () => context.go(AppRoutes.home),
      ),
      actions: actions,
    );
  }

  Widget _buildHistory(
    BuildContext context,
    List<ProductHistoryItem> allItems,
  ) {
    final filter = ref.watch(historyFilterProvider);
    final items = _filterItems(allItems, filter, _searchController.text);
    _lastItemCount = items.length;
    _scheduleFillViewport();
    final visibleItems = items.take(_visibleCount).toList();
    final hasMore = visibleItems.length < items.length;

    final scanned = allItems.length;
    final cocok = allItems.where((i) => i.scanResult.verdict.isSuitable).length;
    final tidakCocok = scanned - cocok;

    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      appBar: _buildHistoryAppBar(
        subtitle: AppLocalizations.of(context).locale.languageCode == 'en'
            ? '$scanned products scanned'
            : '$scanned produk dipindai',
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.sliders_horizontal),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(
              children: [
                // ── Search Bar ─────────────────────────────────────────────
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(_resetBatch),
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: context.tr('Cari produk atau bahan...'),
                    prefixIcon: Icon(
                      LucideIcons.search,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    hintStyle: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            child: Icon(
                              LucideIcons.x,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),

                // ── Filter Chips ───────────────────────────────────────────
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChip(
                        label: context.tr('Semua'),
                        isSelected: filter == HistoryFilter.all,
                        onTap: () => _selectFilter(HistoryFilter.all),
                      ),
                      _FilterChip(
                        label: context.tr('Cocok'),
                        isSelected: filter == HistoryFilter.cocok,
                        onTap: () => _selectFilter(HistoryFilter.cocok),
                      ),
                      _FilterChip(
                        label: context.tr('Tidak Cocok'),
                        isSelected: filter == HistoryFilter.tidakCocok,
                        variant: _ChipVariant.danger,
                        onTap: () => _selectFilter(HistoryFilter.tidakCocok),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ── Dermatological Stats Card ──────────────────────────────
                _StatsCard(
                  scanned: scanned,
                  cocok: cocok,
                  tidakCocok: tidakCocok,
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // ── Product List ───────────────────────────────────────────────────
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.search_x,
                          size: 40,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr('Tidak ada produk ditemukan'),
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                    itemCount: visibleItems.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i >= visibleItems.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: TextButton(
                              key: const Key('history-load-more'),
                              onPressed: () => _loadMoreHistory(items.length),
                              child: Text(
                                context.tr('Muat riwayat lainnya'),
                              ),
                            ),
                          ),
                        );
                      }
                      final item = visibleItems[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: HistoryListItem(
                          item: item,
                          onTap: () => context.push(
                            AppRoutes.analysisPath(item.scanResult.scanId),
                          ),
                          onMarkGood: () =>
                              _showReviewForm(item, initialCocok: true),
                          onMarkBad: () =>
                              _showReviewForm(item, initialCocok: false),
                          selectedRating: _quickRatings[item.historyId],
                          onRatingSelected: (rating) {
                            setState(() {
                              _quickRatings[item.historyId] = rating;
                            });
                            _showReviewForm(
                              item,
                              initialCocok:
                                  item.review?.confirmedMatch ?? true,
                              initialRating: rating,
                              initialComment: item.review?.userNotes ?? '',
                            );
                          },
                          onEditReview: () => _showReviewForm(
                            item,
                            initialCocok:
                                item.review?.confirmedMatch ?? true,
                            initialRating: item.review?.rating.round(),
                            initialComment: item.review?.userNotes ?? '',
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showReviewForm(
    ProductHistoryItem item, {
    required bool initialCocok,
    int? initialRating,
    String initialComment = '',
  }) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ReviewFormSheet(
        item: item,
        initialCocok: initialCocok,
        initialRating: initialRating ?? _quickRatings[item.historyId],
        initialComment: initialComment,
        onSubmit: (rating, cocok, comment) => _submitReview(
          item.scanResult.scanId,
          rating: rating,
          cocok: cocok,
          comment: comment,
        ),
        onDelete: item.review == null
            ? null
            : () => _deleteReview(item.scanResult.scanId),
      ),
    );
    if (!mounted || changed != true) return;
    ref.invalidate(scanHistoryProvider);
    final message = _reviewMessage;
    _reviewMessage = null;
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.tr(message))));
    }
  }

  Future<bool> _submitReview(
    String scanId, {
    required int rating,
    required bool cocok,
    required String comment,
  }) async {
    try {
      await ref
          .read(apiClientProvider)
          .saveScanReview(
            scanId: scanId,
            rating: rating,
            cocok: cocok,
            comment: comment,
          );
      if (!mounted) return false;
      _reviewMessage = 'Ulasan berhasil disimpan.';
      return true;
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return false;
    }
  }

  Future<bool> _deleteReview(String scanId) async {
    try {
      await ref.read(apiClientProvider).deleteScanReview(scanId: scanId);
      if (!mounted) return false;
      _quickRatings.remove(scanId);
      _reviewMessage = 'Ulasan berhasil dihapus.';
      return true;
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return false;
    }
  }
}

// ── Sub-Widgets ───────────────────────────────────────────────────────────────

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.scanned,
    required this.cocok,
    required this.tidakCocok,
  });

  final int scanned;
  final int cocok;
  final int tidakCocok;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, Color(0xFF2D5440)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _StatItem(
              value: '$scanned',
              label: 'Dipindai',
              icon: LucideIcons.scan_line,
            ),
          ),
          _VerticalDivider(),
          Expanded(
            child: _StatItem(
              value: '$cocok',
              label: 'Cocok',
              icon: Icons.check_circle_outline,
              color: AppColors.primaryAccent,
            ),
          ),
          _VerticalDivider(),
          Expanded(
            child: _StatItem(
              value: '$tidakCocok',
              label: 'Tidak Cocok',
              icon: Icons.cancel_outlined,
              color: AppColors.statusDanger,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
    this.color = Colors.white,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(height: 4),
        // Gunakan FittedBox agar teks tidak turun baris atau error saat layar sempit
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AppTypography.headingMedium.copyWith(color: Colors.white),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            context.tr(label),
            style: AppTypography.labelSmall.copyWith(
              color: Colors.white54,
              height: 1.3,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 48,
      // Gunakan withOpacity pengganti withValues
      color: Colors.white.withValues(alpha: 0.15),
    );
  }
}

enum _ChipVariant { normal, danger }

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.variant = _ChipVariant.normal,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final _ChipVariant variant;

  @override
  Widget build(BuildContext context) {
    final activeColor = variant == _ChipVariant.danger
        ? AppColors.statusDanger
        : AppColors.primaryAccent;
    final activeBg = variant == _ChipVariant.danger
        ? AppColors.statusDangerBg
        : AppColors.statusSafeBg;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : AppColors.cardSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : AppColors.borderLight,
          ),
        ),
        child: Text(
          context.tr(label),
          style: AppTypography.labelMedium.copyWith(
            color: isSelected ? activeColor : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
