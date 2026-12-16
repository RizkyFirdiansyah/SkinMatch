import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/features/profile/presentation/help_about_screen.dart';

void main() {
  testWidgets('shows help and app information', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HelpAboutScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Bantuan & Tentang'), findsOneWidget);
    expect(find.text('BANTUAN'), findsOneWidget);
    expect(find.text('TENTANG'), findsOneWidget);
    expect(find.text('Cara kerja skor'), findsOneWidget);
    expect(find.text('FAQ'), findsOneWidget);
    expect(find.text('Tutorial penggunaan'), findsOneWidget);
    expect(find.text('Syarat & ketentuan'), findsOneWidget);
    expect(find.text('1.0.0'), findsOneWidget);

    await tester.tap(find.text('Cara kerja skor'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Skor bukan diagnosis medis'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Tutorial penggunaan'));
    await tester.tap(find.text('Tutorial penggunaan'));
    await tester.pumpAndSettle();
    expect(find.text('Isi profil kulitmu'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pindai daftar bahan'), findsOneWidget);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('FAQ'));
    await tester.tap(find.text('FAQ'));
    await tester.pumpAndSettle();
    expect(
      find.text('Apakah produk katalog dinilai per bahan?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Syarat & ketentuan'));
    await tester.tap(find.text('Syarat & ketentuan'));
    await tester.pumpAndSettle();
    expect(find.text('1. Penggunaan layanan'), findsOneWidget);
    expect(find.text('2. Bukan saran medis'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
  });
}
