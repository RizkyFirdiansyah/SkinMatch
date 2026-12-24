import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/profile/presentation/privacy_data_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'skinmatch_access_token': 'token-uji',
    });
  });

  testWidgets('privacy data confirms and performs history deletion', (
    tester,
  ) async {
    http.Request? captured;
    final apiClient = ApiClient(
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'status': 'success',
            'data': {
              'deleted_scans': 2,
              'retained_saved_scans': 1,
              'image_cleanup_failures': 0,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUrl: 'http://localhost:8000',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          scanHistoryProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: PrivacyDataScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Privasi & Data'), findsOneWidget);
    expect(find.text('0 produk dipindai'), findsOneWidget);
    await tester.tap(find.text('Hapus riwayat scan'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Riwayat scan yang tidak disimpan akan dihapus permanen beserta ulasannya. Produk tersimpan dan analisis katalog akan tetap ada.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Hapus riwayat'));
    await tester.pumpAndSettle();

    expect(captured?.method, 'DELETE');
    expect(captured?.url.path, '/api/scans/history');
    expect(
      find.text(
        'Riwayat berhasil dihapus. 2 scan dihapus; 1 produk tersimpan dipertahankan.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('account deletion asks for password and reports rejection', (
    tester,
  ) async {
    http.Request? captured;
    final apiClient = ApiClient(
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({'detail': 'Kata sandi salah'}),
          401,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUrl: 'http://localhost:8000',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(apiClient),
          scanHistoryProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: PrivacyDataScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Hapus Akun Saya'));
    await tester.tap(find.text('Hapus Akun Saya'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Wrong123!');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus akun'));
    await tester.pumpAndSettle();

    expect(captured?.method, 'DELETE');
    expect(captured?.url.path, '/api/auth/account');
    expect(jsonDecode(captured!.body), {'password': 'Wrong123!'});
    expect(find.text('Kata sandi salah'), findsOneWidget);
  });
}
