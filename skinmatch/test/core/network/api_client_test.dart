import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/shared/models/product_catalog_models.dart';
import 'package:skinmatch/shared/models/skinmatch_models.dart';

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

  Map<String, dynamic> productSearchPayload(String imageUrl) => {
    'success': true,
    'message': 'Ditemukan 1 produk',
    'data': {
      'products': [
        {
          'id': 1,
          'name': 'Serum',
          'brand': 'Brand A',
          'category': 'Serum',
          'category_slug': 'serum',
          'ingredients': ['Aqua', 'Niacinamide'],
          'image_url': imageUrl,
          'bpom_number': null,
          'price': 50000,
        },
      ],
      'pagination': {'total': 1, 'limit': 10, 'offset': 0, 'has_more': false},
    },
  };

  test(
    'getScanDetail melempar ScanProcessingException saat masih diproses',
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
    },
  );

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

  test('deleteScanHistory menghapus riwayat dengan autentikasi', () async {
    http.Request? captured;
    final client = buildClient((request) async {
      captured = request;
      return jsonResponse({
        'status': 'success',
        'data': {
          'deleted_scans': 3,
          'retained_saved_scans': 2,
          'image_cleanup_failures': 0,
        },
      });
    });

    final result = await client.deleteScanHistory();

    expect(captured?.method, 'DELETE');
    expect(captured?.url.path, '/api/scans/history');
    expect(captured?.headers['authorization'], 'Bearer token-uji');
    expect(result.deletedScans, 3);
    expect(result.retainedSavedScans, 2);
    expect(result.imageCleanupFailures, 0);
  });

  test('deleteAccount mengirim kata sandi dan membersihkan token', () async {
    http.Request? captured;
    final client = buildClient((request) async {
      captured = request;
      return jsonResponse({
        'status': 'success',
        'data': {'deleted': true, 'image_cleanup_failures': 0},
      });
    });

    final cleanupFailures = await client.deleteAccount(password: 'Correct123!');

    expect(captured?.method, 'DELETE');
    expect(captured?.url.path, '/api/auth/account');
    expect(captured?.headers['authorization'], 'Bearer token-uji');
    expect(jsonDecode(captured!.body), {'password': 'Correct123!'});
    expect(cleanupFailures, 0);
    expect(await client.hasSession(), isFalse);
  });

  test('getScanDetail membuang disclaimer katalog dari peringatan', () async {
    final payload = readyPayload();
    final data = payload['data']! as Map<String, dynamic>;
    final classification = data['classification']! as Map<String, dynamic>;
    classification['warnings'] = [
      'Analisis memakai komposisi bahan dari data katalog produk.',
      'Bahan yang perlu diperhatikan untuk kulit berminyak: Niacinamide.',
    ];
    final client = buildClient((_) async => jsonResponse(payload));

    final result = await client.getScanDetail('7');

    expect(
      result.keyWarning,
      'Bahan yang perlu diperhatikan untuk kulit berminyak: Niacinamide.',
    );
  });

  test(
    'getScanDetail mengembalikan keyWarning null bila hanya disclaimer',
    () async {
      final payload = readyPayload();
      final data = payload['data']! as Map<String, dynamic>;
      final classification = data['classification']! as Map<String, dynamic>;
      classification['warnings'] = [
        'Analisis memakai komposisi bahan dari data katalog produk.',
      ];
      final client = buildClient((_) async => jsonResponse(payload));

      final result = await client.getScanDetail('7');

      expect(result.keyWarning, isNull);
    },
  );

  test(
    'getScanDetail memakai band perlu_perhatian untuk label verdict',
    () async {
      final payload = readyPayload();
      final data = payload['data']! as Map<String, dynamic>;
      final classification = data['classification']! as Map<String, dynamic>;
      classification['band'] = 'perlu_perhatian';
      final client = buildClient((_) async => jsonResponse(payload));

      final result = await client.getScanDetail('7');

      expect(result.verdict, SuitabilityVerdict.perluPerhatian);
      expect(result.verdict.label, 'Perlu Perhatian');
      expect(result.verdict.isSuitable, isTrue);
    },
  );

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

  test(
    'searchCatalogProducts menyelesaikan path gambar relatif ke base URL',
    () async {
      final client = buildClient(
        (_) async =>
            jsonResponse(productSearchPayload('/uploads/products/a.jpg')),
      );

      final page = await client.searchCatalogProducts();

      expect(
        page.products.single.imageUrl,
        'http://localhost:8000/uploads/products/a.jpg',
      );
    },
  );

  test(
    'searchCatalogProducts mengarahkan ulang URL loopback ke host backend',
    () async {
      final client = ApiClient(
        client: MockClient(
          (_) async => jsonResponse(
            productSearchPayload(
              'http://localhost:8000/uploads/products/a.jpg',
            ),
          ),
        ),
        baseUrl: 'http://192.168.1.10:8000',
      );

      final page = await client.searchCatalogProducts();

      expect(
        page.products.single.imageUrl,
        'http://192.168.1.10:8000/uploads/products/a.jpg',
      );
    },
  );

  test(
    'searchCatalogProducts mempertahankan URL absolut non-loopback',
    () async {
      final client = buildClient(
        (_) async => jsonResponse(
          productSearchPayload('https://cdn.example.com/products/a.jpg'),
        ),
      );

      final page = await client.searchCatalogProducts();

      expect(
        page.products.single.imageUrl,
        'https://cdn.example.com/products/a.jpg',
      );
    },
  );

  test(
    'searchCatalogProducts mengirim parameter filter dan membaca ingredients',
    () async {
      http.Request? captured;
      final client = buildClient((request) async {
        captured = request;
        return jsonResponse(productSearchPayload('/uploads/products/a.jpg'));
      });

      final page = await client.searchCatalogProducts(
        keyword: '  serum ',
        searchIn: 'ingredient',
        filters: const ProductSearchFilters(
          categories: {'serum'},
          brands: {'Brand A'},
          priceEnabled: true,
          minimumPrice: 10000,
          maximumPrice: 50000,
          includeIngredients: ['Niacinamide'],
          excludeIngredients: ['Parfum'],
        ),
        sortBy: 'price_desc',
        limit: 30,
        offset: 60,
      );

      expect(captured!.url.queryParameters, {
        'search_in': 'ingredient',
        'sort_by': 'price_desc',
        'limit': '30',
        'offset': '60',
        'keyword': 'serum',
        'categories': 'serum',
        'brands': 'Brand A',
        'min_price': '10000.0',
        'max_price': '50000.0',
        'include_ingredients': 'Niacinamide',
        'exclude_ingredients': 'Parfum',
      });
      expect(page.products.single.ingredients, ['Aqua', 'Niacinamide']);
    },
  );

  test(
    'scanDetailProvider mencoba lagi setelah koneksi putus sesaat',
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
    },
  );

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
