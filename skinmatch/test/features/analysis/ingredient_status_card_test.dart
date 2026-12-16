import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/features/analysis/widgets/ingredient_status_card.dart';
import 'package:skinmatch/shared/models/skinmatch_models.dart';

void main() {
  testWidgets('unknown ingredient explains that its safety is undetermined', (
    tester,
  ) async {
    const explanation =
        'Informasi tentang bahan ini belum cukup untuk menilai pengaruhnya pada kulit. '
        'Artinya, sistem belum dapat menyimpulkan apakah bahan ini aman atau berisiko.';
    const ingredient = IngredientItem(
      id: 'unknown-ingredient',
      inciName: 'Example Extract',
      cleanName: 'Example Extract',
      category: IngredientSafetyCategory.unknown,
      comedogenicRating: 0,
      irritancyRating: 0,
      functionDescription: 'belum ada di tabel aturan',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: IngredientStatusCard(ingredient: ingredient)),
      ),
    );

    expect(find.text('BELUM DIKETAHUI'), findsOneWidget);
    expect(find.text(explanation), findsOneWidget);
    expect(find.text('belum ada di tabel aturan'), findsNothing);
  });
}
