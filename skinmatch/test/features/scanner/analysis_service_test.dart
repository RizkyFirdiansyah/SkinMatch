import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skinmatch/core/network/api_client.dart';
import 'package:skinmatch/features/scanner/data/analysis_service.dart';
import 'package:skinmatch/features/scanner/data/scanner_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File image;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({
      'skinmatch_access_token': 'token-uji',
    });
    tempDir = await Directory.systemTemp.createTemp('skinmatch_analysis_');
    image = File('${tempDir.path}${Platform.pathSeparator}scan.jpg')
      ..writeAsBytesSync(List<int>.filled(64, 0));
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  ApiClient buildClient(Future<http.Response> Function(http.Request) handler) {
    return ApiClient(
      client: MockClient(handler),
      baseUrl: 'http://localhost:8000',
    );
  }

  CapturedScan captured() => CapturedScan(
        file: image,
        byteSize: 64,
        source: ScanSource.camera,
      );

  http.Response jsonResponse(Map<String, dynamic> body, {int status = 200}) {
    return http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
  }

  test('submit mengembalikan scan_id dari respons 202', () async {
    final service = ApiAnalysisService(
      buildClient(
        (_) async => jsonResponse({
          'status': 'processing',
          'message': 'Gambar diterima. Analisis sedang berjalan.',
          'data': {'scan_id': 42, 'status': 'processing'},
        }, status: 202),
      ),
    );

    final scanId = await service.submit(captured());

    expect(scanId, '42');
  });

  test('submit memetakan 503 menjadi analysisUnavailable', () async {
    final service = ApiAnalysisService(
      buildClient(
        (_) async => jsonResponse({
          'detail': 'Model analisis masih disiapkan. Coba lagi beberapa detik lagi.',
        }, status: 503),
      ),
    );

    await expectLater(
      service.submit(captured()),
      throwsA(
        isA<ScannerFailure>().having(
          (failure) => failure.code,
          'code',
          ScannerErrorCode.analysisUnavailable,
        ),
      ),
    );
  });

  test('submit memetakan kegagalan lain menjadi analysisFailed', () async {
    final service = ApiAnalysisService(
      buildClient(
        (_) async => jsonResponse({'detail': 'Server error'}, status: 500),
      ),
    );

    await expectLater(
      service.submit(captured()),
      throwsA(
        isA<ScannerFailure>().having(
          (failure) => failure.code,
          'code',
          ScannerErrorCode.analysisFailed,
        ),
      ),
    );
  });
}
