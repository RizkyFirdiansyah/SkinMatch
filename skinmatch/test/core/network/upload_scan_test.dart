import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:skinmatch/core/network/api_client.dart';

class _RecordingClient extends http.BaseClient {
  String? requestBody;
  Map<String, String>? requestHeaders;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestHeaders = request.headers;
    requestBody = utf8.decode(await request.finalize().toBytes());
    return http.StreamedResponse(
      Stream<List<int>>.value(
        utf8.encode('{"status":"success","data":{"scan_id":12}}'),
      ),
      200,
    );
  }
}

void main() {
  test(
    'uploadScan includes a trimmed optional product name in multipart form',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'skinmatch_access_token': 'test-token',
      });
      final client = _RecordingClient();
      final apiClient = ApiClient(
        client: client,
        storage: const FlutterSecureStorage(),
        baseUrl: 'http://localhost:8000',
      );
      addTearDown(apiClient.close);
      final tempDirectory = await Directory.systemTemp.createTemp(
        'skinmatch-upload-test-',
      );
      addTearDown(() => tempDirectory.delete(recursive: true));
      final imageFile = File(
        '${tempDirectory.path}${Platform.pathSeparator}scan.jpg',
      );
      await imageFile.writeAsBytes(utf8.encode('image-bytes'));

      await apiClient.uploadScan(
        XFile(imageFile.path),
        productName: '  Hydrating Serum  ',
      );

      expect(client.requestBody, contains('name="product_name"'));
      expect(client.requestBody, contains('\r\n\r\nHydrating Serum\r\n'));
      expect(client.requestHeaders?['Authorization'], 'Bearer test-token');
    },
  );
}
