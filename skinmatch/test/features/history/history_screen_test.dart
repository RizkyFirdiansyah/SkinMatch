import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/history/presentation/history_screen.dart';
import 'package:skinmatch/shared/models/skinmatch_models.dart';

void main() {
  testWidgets('riwayat dimuat 10 per batch saat discroll', (tester) async {
    final items = List.generate(15, (index) => _historyItem(index + 1));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          scanHistoryProvider.overrideWith((ref) async => items),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Produk 1'), findsOneWidget);
    expect(find.text('Produk 15'), findsNothing);
    // Statistik tetap menghitung seluruh riwayat, bukan hanya batch pertama.
    expect(find.text('15'), findsOneWidget);

    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -1600),
      1600,
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -1600),
      1600,
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(ListView).last,
      const Offset(0, -1600),
      1600,
    );
    await tester.pumpAndSettle();

    expect(find.text('Produk 15'), findsOneWidget);
  });
}

ProductHistoryItem _historyItem(int index) {
  return ProductHistoryItem(
    historyId: '$index',
    scanResult: ScanAnalysisResult(
      scanId: '$index',
      userId: 'user-1',
      timestamp: '24/11/2026 04:00',
      brand: 'Brand',
      productName: 'Produk $index',
      verdict: index.isEven
          ? SuitabilityVerdict.cocok
          : SuitabilityVerdict.tidakCocok,
      comedogenicScale: 'Belum tersedia',
      formulaPh: 'Belum tersedia',
      ingredients: const [],
      routineRecommendation: 'Hasil analisis',
    ),
    trialStatus: TrialStatus.unreviewed,
    aiFeedbackApplied: false,
  );
}