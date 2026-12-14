import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/app_router.dart';
import '../../../shared/models/saved_product_models.dart';

class SavedProductsScreen extends ConsumerWidget {
  const SavedProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedProducts = ref.watch(savedProductsProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundSoft,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundSoft,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          context.tr('Produk tersimpan'),
          style: AppTypography.headingSmall.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.profile);
            }
          },
        ),
      ),
      body: savedProducts.when(
        data: (items) => RefreshIndicator(
          onRefresh: () =>
              ref.refresh(savedProductsProvider.future).then<void>((_) {}),
          child: items.isEmpty
              ? _emptyState(context)
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _SavedProductCard(
                    item: items[index],
                    onTap: () => context.push(
                      AppRoutes.analysisPath(items[index].scanId),
                    ),
                    onRemove: () =>
                        _removeSavedProduct(context, ref, items[index]),
                  ),
                ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _errorState(context, ref, error),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.bookmark_border_rounded,
                    size: 44,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('Belum ada produk tersimpan'),
                    style: AppTypography.headingSmall.copyWith(
                      color: AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      'Simpan produk dari hasil analisis untuk melihatnya di sini.',
                    ),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorState(BuildContext context, WidgetRef ref, Object error) {
    final message = error is ApiException && error.statusCode == 401
        ? context.tr('Sesi Anda berakhir. Silakan masuk kembali.')
        : '${context.tr('Produk tersimpan tidak dapat dimuat')}: $error';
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
              onPressed: () => ref.invalidate(savedProductsProvider),
              child: Text(context.tr('Coba Lagi')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeSavedProduct(
    BuildContext context,
    WidgetRef ref,
    SavedProductItem item,
  ) async {
    try {
      await ref.read(apiClientProvider).removeSavedProduct(item.scanId);
      ref.invalidate(savedProductsProvider);
      ref.invalidate(scanHistoryProvider);
      ref.invalidate(scanDetailProvider(item.scanId));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.tr('Produk dihapus dari simpanan.'))),
        );
    } on ApiException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class _SavedProductCard extends StatelessWidget {
  const _SavedProductCard({
    required this.item,
    required this.onTap,
    required this.onRemove,
  });

  final SavedProductItem item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final resultColor = item.result?.trim().toLowerCase() == 'cocok'
        ? AppColors.statusSafe
        : AppColors.statusDanger;

    return Material(
      color: AppColors.cardSurface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _thumbnail(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.brand ?? context.tr('Merek belum tersedia'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (item.result != null || item.timestamp != null) ...[
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (item.result != null)
                            Text(
                              context.tr(item.result!),
                              style: AppTypography.labelSmall.copyWith(
                                color: resultColor,
                              ),
                            ),
                          if (item.timestamp != null)
                            Text(
                              item.timestamp!,
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: context.tr('Hapus dari simpanan'),
                onPressed: onRemove,
                icon: const Icon(Icons.bookmark_remove_outlined),
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumbnail(BuildContext context) {
    final imageUrl = item.imageUrl;
    if (imageUrl == null) return _thumbnailPlaceholder();
    return Image.network(
      imageUrl,
      width: 64,
      height: 64,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _thumbnailPlaceholder(),
    );
  }

  Widget _thumbnailPlaceholder() {
    return Container(
      width: 64,
      height: 64,
      color: AppColors.backgroundClean,
      alignment: Alignment.center,
      child: Icon(Icons.spa_outlined, color: AppColors.primaryAccent),
    );
  }
}
