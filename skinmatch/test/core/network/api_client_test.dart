import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skinmatch/core/network/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'skinmatch_access_token': 'token-uji',
    });
  });

  ApiClient buildClient(Future<http.Response> Function(http.Request) handler) {
    return ApiClient(
      client: MockClient(handler),
      baseUrl: 'http://localhost:8000',
    );
  }

  http.Response jsonResponse(Map<String, dynamic> body, {int status = 200}) {
    return http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
  }

  Map<String, dynamic> readyPayload() => {
        'status': 'success',
        'data': {
          'scan_id': 7,
          'user_id': 1,
          'status': 'ready',
          'error': null,
          'timestamp': '2026-11-24T10:00:00',
          'image_url': '/uploads/scans/a.jpg',
          'ocr_result': {'raw_text': 'AQUA, GLYCERIN', 'confidence': 95.0},
          'classification': {
            'result': 'cocok',
            'result_code': 0,
            'confidence': 88.0,
            'explanation': 'Produk ini cocok.',
            'ingredients_analysis': {
              'safe': [
                {'name': 'Aqua', 'function': 'Pelarut', 'risk_level': 'safe'},
              ],
              'risky': <Object>[],
              'unknown': <Object>[],
            },
            'warnings': <Object>[],
            'recommendations': 'Produk ini aman digunakan',
          },
        },
      };

  test('getScanDetail melempar ScanProcessingException saat masih diproses',
      () async {
    final client = buildClient(
      (_) async => jsonResponse({
        'status': 'success',
        'data': {'scan_id': 7, 'status': 'processing'},
      }),
    );

    await expectLater(
      client.getScanDetail('7'),
      throwsA(isA<ScanProcessingException>()),
    );
  });

  test('getScanDetail melempar ApiException saat analisis gagal', () async {
    final client = buildClient(
      (_) async => jsonResponse({
        'status': 'success',
        'data': {
          'scan_id': 7,
          'status': 'failed',
          'error': 'ValueError: gambar tidak dapat dibaca',
        },
      }),
    );

    await expectLater(
      client.getScanDetail('7'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          'Analisis gambar gagal. Silakan pindai ulang.',
        ),
      ),
    );
  });

  test('getScanDetail mem-parse hasil yang sudah siap', () async {
    final client = buildClient((_) async => jsonResponse(readyPayload()));

    final result = await client.getScanDetail('7');

    expect(result.scanId, '7');
    expect(result.verdict.label, 'Cocok');
    expect(result.ingredients.single.inciName, 'Aqua');
    expect(result.keyWarning, isNull);
  });

  test('scanDetailProvider menunggu sampai server menyatakan siap', () async {
    var calls = 0;
    final client = buildClient((_) async {
      calls++;
      if (calls < 3) {
        return jsonResponse({
          'status': 'success',
          'data': {'scan_id': 7, 'status': 'processing'},
        });
      }
      return jsonResponse(readyPayload());
    });

    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(client)],
    );
    addTearDown(container.dispose);

    // Pertahankan provider tetap hidup selama polling berjalan.
    final subscription = container.listen(scanDetailProvider('7'), (_, _) {});
    addTearDown(subscription.close);

    final result = await container.read(scanDetailProvider('7').future);

    expect(result.verdict.label, 'Cocok');
    expect(calls, 3);
  });

  test('scanDetailProvider mencoba lagi setelah koneksi putus sesaat',
      () async {
    var calls = 0;
    final client = buildClient((_) async {
      calls++;
      if (calls == 1) {
        throw http.ClientException('koneksi terputus');
      }
      return jsonResponse(readyPayload());
    });

    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(client)],
    );
    addTearDown(container.dispose);

    final subscription = container.listen(scanDetailProvider('7'), (_, _) {});
    addTearDown(subscription.close);

    final result = await container.read(scanDetailProvider('7').future);

    expect(result.verdict.label, 'Cocok');
    expect(calls, 2);
  });

  test('login menerjemahkan kegagalan koneksi menjadi pesan yang jelas',
      () async {
    final client = buildClient((_) async {
      throw http.ClientException('Failed host lookup');
    });

    await expectLater(
      client.login(email: 'qa.user1@example.com', password: 'rahasia'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          contains('Gagal terhubung ke server'),
        ),
      ),
    );
  });

  test('getScanDetail mem-parse verdict sangat_tidak_cocok', () async {
    final payload = readyPayload();
    payload['data']['classification']['result'] = 'sangat_tidak_cocok';
    final client = buildClient((_) async => jsonResponse(payload));

    final result = await client.getScanDetail('7');

    expect(result.verdict.label, 'Sangat Tidak Dianjurkan');
    expect(result.verdict.isSuitable, isFalse);
  });
}
