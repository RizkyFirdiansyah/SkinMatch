import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/product_search/presentation/product_search_filter_sheet.dart';
import 'package:skinmatch/features/product_search/presentation/product_search_screen.dart';
import 'package:skinmatch/shared/models/product_catalog_models.dart';

void main() {
  testWidgets('mode pencarian dan urutan mengirim parameter terpilih', (
    tester,
  ) async {
    final apiClient = _FakeSearchApiClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: ProductSearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(apiClient.calls, hasLength(1));
    expect(apiClient.calls.single.searchIn, 'all');
    expect(apiClient.calls.single.sortBy, 'name');
    expect(find.textContaining('Bahan: Aqua, Niacinamide'), findsOneWidget);

    await tester.tap(find.text('Bahan'));
    await tester.pumpAndSettle();
    expect(apiClient.calls.last.searchIn, 'ingredient');

    await tester.enterText(find.byType(TextField).first, 'niacinamide');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(apiClient.calls.last.keyword, 'niacinamide');
    expect(apiClient.calls.last.searchIn, 'ingredient');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Harga terendah').last);
    await tester.pumpAndSettle();
    expect(apiClient.calls.last.sortBy, 'price_asc');

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Harga tertinggi').last);
    await tester.pumpAndSettle();
    expect(apiClient.calls.last.sortBy, 'price_desc');
  });

  testWidgets('filter merek dan bahan yang diketik langsung diterapkan', (
    tester,
  ) async {
    final apiClient = _FakeSearchApiClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: ProductSearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Buka filter'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Brand A'));
    await tester.pumpAndSettle();

    final sheetFields = find.descendant(
      of: find.byType(ProductSearchFilterSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(sheetFields.first, 'Niacinamide');
    await tester.tap(find.text('Tampilkan produk'));
    await tester.pumpAndSettle();

    final call = apiClient.calls.last;
    expect(call.filters.brands, contains('Brand A'));
    expect(call.filters.includeIngredients, contains('Niacinamide'));
    expect(find.text('Mengandung Niacinamide'), findsOneWidget);
  });

  testWidgets('hasil pencarian dimuat 10 per batch saat discroll', (
    tester,
  ) async {
    final apiClient = _PagedSearchApiClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: ProductSearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(apiClient.calls.first.limit, 10);
    expect(apiClient.calls.first.offset, 0);
    expect(apiClient.calls, hasLength(1));
    expect(find.text('Produk 1'), findsOneWidget);

    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -2400),
      2400,
    );
    await tester.pumpAndSettle();

    expect(apiClient.calls.length, greaterThanOrEqualTo(2));
    expect(apiClient.calls.last.offset, 10);
  });
}

class _SearchCall {
  const _SearchCall({
    required this.keyword,
    required this.searchIn,
    required this.filters,
    required this.sortBy,
    required this.limit,
    required this.offset,
  });

  final String keyword;
  final String searchIn;
  final ProductSearchFilters filters;
  final String sortBy;
  final int limit;
  final int offset;
}

class _FakeSearchApiClient extends ApiClient {
  final calls = <_SearchCall>[];

  @override
  Future<ProductCatalogPage> searchCatalogProducts({
    String keyword = '',
    String searchIn = 'all',
    ProductSearchFilters filters = const ProductSearchFilters(),
    String sortBy = 'name',
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add(
      _SearchCall(
        keyword: keyword,
        searchIn: searchIn,
        filters: filters,
        sortBy: sortBy,
        limit: limit,
        offset: offset,
      ),
    );
    return ProductCatalogPage(
      products: const [
        ProductCatalogItem(
          id: 1,
          name: 'Brightening Serum',
          brand: 'Brand A',
          category: 'Serum',
          categorySlug: 'serum',
          ingredients: ['Aqua', 'Niacinamide'],
          bpomNumber: 'NA123',
          price: 75000,
        ),
      ],
      total: 1,
      offset: offset,
      hasMore: false,
    );
  }

  @override
  Future<List<ProductCategoryOption>> getProductCategories() async =>
      const [ProductCategoryOption(name: 'Serum', slug: 'serum')];

  @override
  Future<List<String>> getProductBrands() async => const ['Brand A'];
}

class _PagedSearchApiClient extends ApiClient {
  final calls = <_SearchCall>[];
  static const _total = 15;

  @override
  Future<ProductCatalogPage> searchCatalogProducts({
    String keyword = '',
    String searchIn = 'all',
    ProductSearchFilters filters = const ProductSearchFilters(),
    String sortBy = 'name',
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add(
      _SearchCall(
        keyword: keyword,
        searchIn: searchIn,
        filters: filters,
        sortBy: sortBy,
        limit: limit,
        offset: offset,
      ),
    );
    final end = (offset + limit).clamp(0, _total);
    return ProductCatalogPage(
      products: [
        for (var i = offset; i < end; i++)
          ProductCatalogItem(
            id: i + 1,
            name: 'Produk ${i + 1}',
            brand: 'Brand A',
            category: 'Serum',
            categorySlug: 'serum',
            ingredients: const ['Aqua'],
            price: 50000,
          ),
      ],
      total: _total,
      offset: offset,
      hasMore: end < _total,
    );
  }

  @override
  Future<List<ProductCategoryOption>> getProductCategories() async =>
      const [ProductCategoryOption(name: 'Serum', slug: 'serum')];

  @override
  Future<List<String>> getProductBrands() async => const ['Brand A'];
}
