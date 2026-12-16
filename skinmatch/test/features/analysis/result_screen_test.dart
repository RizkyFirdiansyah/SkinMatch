import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/analysis/presentation/result_screen.dart';
import 'package:skinmatch/shared/models/skinmatch_models.dart';

void main() {
  testWidgets('saving analysis result calls the saved-products API', (
    tester,
  ) async {
    final apiClient = _ResultApiClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: ResultScreen(scanId: '42')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('analysis-save-product-button')));
    await tester.pumpAndSettle();

    expect(apiClient.savedScanIds, ['42']);
    expect(find.text('Tersimpan'), findsOneWidget);
  });

  testWidgets(
    'kartu kecocokan tidak menimpa tag hero pada layar sempit',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final apiClient = _ResultApiClient(
        productName:
            'Avoskin Miraculous Refining Serum with Alpha Arbutin and '
            'Niacinamide for Brightening',
        fromCatalog: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(apiClient)],
          child: const MaterialApp(home: ResultScreen(scanId: '42')),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final tagRect = tester.getRect(find.text('Komposisi Katalog'));
      final verdictTagRect = tester.getRect(find.text('COCOK'));
      final cardTitleRect = tester.getRect(
        find.byKey(const Key('analysis-suitability-title')),
      );

      expect(tagRect.bottom, lessThanOrEqualTo(cardTitleRect.top));
      expect(verdictTagRect.bottom, lessThanOrEqualTo(cardTitleRect.top));
    },
  );

  testWidgets('tag dan judul kartu mengikuti band perlu perhatian', (
    tester,
  ) async {
    final apiClient = _ResultApiClient(
      verdict: SuitabilityVerdict.perluPerhatian,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: ResultScreen(scanId: '42')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PERLU PERHATIAN'), findsOneWidget);
    expect(find.text('Perlu Perhatian'), findsOneWidget);
    expect(find.text('COCOK'), findsNothing);
  });

  testWidgets('keterangan kecocokan tampil penuh tanpa dipotong', (
    tester,
  ) async {
    const recommendation =
        'Formula ini biasa saja untuk tipe kulit Anda: ada bahan yang '
        'membantu, tetapi ada juga yang perlu diwaspadai. Pertimbangkan uji '
        'di area kecil sebelum dipakai rutin.';
    final apiClient = _ResultApiClient(routineRecommendation: recommendation);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
        child: const MaterialApp(home: ResultScreen(scanId: '42')),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text(recommendation));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
  });
}

class _ResultApiClient extends ApiClient {
  _ResultApiClient({
    this.productName = 'Daily Moisturizer',
    this.fromCatalog = false,
    this.verdict = SuitabilityVerdict.cocok,
    this.routineRecommendation = 'Cocok',
  });

  final String productName;
  final bool fromCatalog;
  final SuitabilityVerdict verdict;
  final String routineRecommendation;
  final savedScanIds = <String>[];

  @override
  Future<ScanAnalysisResult> getScanDetail(String scanId) async =>
      ScanAnalysisResult(
        scanId: scanId,
        userId: '1',
        timestamp: '01/12/2026 08:00',
        brand: 'Brand A',
        productName: productName,
        verdict: verdict,
        comedogenicScale: 'Belum tersedia',
        formulaPh: 'Belum tersedia',
        ingredients: const [],
        routineRecommendation: routineRecommendation,
        fromCatalog: fromCatalog,
        isSaved: savedScanIds.contains(scanId),
      );

  @override
  Future<void> saveProduct(String scanId) async {
    savedScanIds.add(scanId);
  }
}
