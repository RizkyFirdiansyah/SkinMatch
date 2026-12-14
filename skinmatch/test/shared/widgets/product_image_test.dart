import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/shared/widgets/product_image.dart';

void main() {
  testWidgets('menampilkan inisial brand saat URL gambar kosong', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductImage(imageUrl: null, fallbackText: 'wardah'),
        ),
      ),
    );

    expect(find.text('W'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('menampilkan ikon fallback saat URL hanya spasi', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ProductImage(imageUrl: '   ')),
      ),
    );

    expect(find.byIcon(Icons.spa_outlined), findsOneWidget);
  });
}
