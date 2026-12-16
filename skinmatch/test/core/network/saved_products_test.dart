import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skinmatch/core/network/api_client.dart';

void main() {
  test(
    'saved products are fetched, saved, and removed through the API',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'skinmatch_access_token': 'test-token',
      });
      final requests = <http.Request>[];
      final apiClient = ApiClient(
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'status': 'success',
                'data': {
                  'saved_products': [
                    {
                      'saved_id': 3,
                      'scan_id': 42,
                      'product_name': 'Skin Cream',
                      'brand': 'Brand A',
                      'result': 'cocok',
                      'timestamp': '2026-12-01T08:00:00',
                      'thumbnail_url': '/uploads/product.jpg',
                    },
                  ],
                  'total_items': 1,
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'status': 'success',
              'data': {'scan_id': 42},
            }),
            200,
          );
        }),
        storage: const FlutterSecureStorage(),
        baseUrl: 'http://localhost:8000',
      );
      addTearDown(apiClient.close);

      final products = await apiClient.getSavedProducts();
      await apiClient.saveProduct('42');
      await apiClient.removeSavedProduct('42');

      expect(products, hasLength(1));
      expect(products.single.scanId, '42');
      expect(products.single.productName, 'Skin Cream');
      expect(products.single.brand, 'Brand A');
      expect(requests.map((request) => request.method), [
        'GET',
        'POST',
        'DELETE',
      ]);
      expect(requests.map((request) => request.url.path), [
        '/api/saved-products',
        '/api/saved-products/42',
        '/api/saved-products/42',
      ]);
      expect(
        requests.every(
          (request) => request.headers['authorization'] == 'Bearer test-token',
        ),
        isTrue,
      );
    },
  );
}
