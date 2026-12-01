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
}

class _ResultApiClient extends ApiClient {
  final savedScanIds = <String>[];

  @override
  Future<ScanAnalysisResult> getScanDetail(String scanId) async =>
      ScanAnalysisResult(
        scanId: scanId,
        userId: '1',
        timestamp: '01/12/2026 08:00',
        brand: 'Brand A',
        productName: 'Daily Moisturizer',
        verdict: SuitabilityVerdict.cocok,
        comedogenicScale: 'Belum tersedia',
        formulaPh: 'Belum tersedia',
        ingredients: const [],
        routineRecommendation: 'Cocok',
        isSaved: savedScanIds.contains(scanId),
      );

  @override
  Future<void> saveProduct(String scanId) async {
    savedScanIds.add(scanId);
  }
}
