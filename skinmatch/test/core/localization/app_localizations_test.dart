import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/core/localization/app_localizations.dart';

void main() {
  group('AppLocalizations', () {
    testWidgets('uses source text when the localization delegate is absent', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(builder: (context) => Text(context.tr('Cocok'))),
        ),
      );

      expect(find.text('Cocok'), findsOneWidget);
    });

    test(
      'translates English labels and leaves Indonesian labels unchanged',
      () {
        expect(
          const AppLocalizations(Locale('en')).text('Preferensi'),
          'Preferences',
        );
        expect(
          const AppLocalizations(Locale('id')).text('Preferensi'),
          'Preferensi',
        );
      },
    );

    test('translates unknown ingredient guidance', () {
      const explanation =
          'Informasi tentang bahan ini belum cukup untuk menilai pengaruhnya pada kulit. '
          'Artinya, sistem belum dapat menyimpulkan apakah bahan ini aman atau berisiko.';

      expect(
        const AppLocalizations(Locale('en')).text(explanation),
        'There is not enough information to assess this ingredient’s effect on skin. The system cannot determine whether it is safe or risky.',
      );
    });

    test('translates dynamic scan and review labels', () {
      const localizations = AppLocalizations(Locale('en'));

      expect(localizations.text('3 produk ditemukan'), '3 products found');
      expect(localizations.text('Beri nilai 5 bintang'), 'Rate 5 stars');
      expect(localizations.text('Dipindai 12 Jan'), 'Scanned 12 Jan');
      expect(
        localizations.text('Mengandung Niacinamide'),
        'Contains Niacinamide',
      );
    });
  });
}
