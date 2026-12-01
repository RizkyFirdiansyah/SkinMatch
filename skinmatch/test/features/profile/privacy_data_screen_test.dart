import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/profile/presentation/privacy_data_screen.dart';

void main() {
  testWidgets('privacy data actions explain unsupported deletion', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [scanHistoryProvider.overrideWith((ref) async => [])],
        child: const MaterialApp(home: PrivacyDataScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Privasi & Data'), findsOneWidget);
    expect(find.text('0 produk dipindai'), findsOneWidget);
    expect(find.text('Pengelolaan dan ekspor data'), findsNothing);

    await tester.tap(find.text('Hapus riwayat scan'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Penghapusan seluruh riwayat scan belum didukung di aplikasi. Tidak ada data yang dihapus.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Hapus Akun Saya'));
    await tester.tap(find.text('Hapus Akun Saya'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Penghapusan akun dan data belum tersedia di aplikasi. Tidak ada data yang dihapus.',
      ),
      findsOneWidget,
    );
  });
}
