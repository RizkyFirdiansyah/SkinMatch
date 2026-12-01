import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import 'scanner_models.dart';

/// Titik integrasi ke backend `POST /api/scans`.
///
/// Endpoint membalas 202 segera setelah gambar diterima; OCR berjalan di latar
/// belakang dan hasilnya diambil `ResultScreen` lewat `GET /api/scans/{id}`.
/// Artinya [submit] hanya mengurus unggahan, bukan menunggu analisis selesai.
abstract interface class AnalysisService {
  Future<String> submit(CapturedScan scan);
}

class ApiAnalysisService implements AnalysisService {
  const ApiAnalysisService(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<String> submit(CapturedScan scan) async {
    try {
      final result = await _apiClient.uploadScan(
        XFile(scan.file.path),
        productName: scan.productName,
      );
      final scanId = result['scan_id'];
      if (scanId is int && scanId > 0) return scanId.toString();
      throw const ScannerFailure(
        ScannerErrorCode.analysisFailed,
        'Server tidak mengembalikan ID pindai yang valid.',
      );
    } on ApiException catch (error) {
      // 503 = model OCR masih disiapkan di server. Bedakan pesannya agar
      // pengguna tahu cukup menunggu, bukan memotret ulang.
      if (error.statusCode == 503) {
        throw ScannerFailure(
          ScannerErrorCode.analysisUnavailable,
          error.message,
        );
      }
      throw ScannerFailure(ScannerErrorCode.analysisFailed, error.message);
    }
  }
}

/// Dipakai widget test dan pratinjau tanpa backend.
class DummyAnalysisService implements AnalysisService {
  const DummyAnalysisService({
    this.delay = const Duration(milliseconds: 900),
    this.scanId = 'demo-scan-001',
  });

  final Duration delay;
  final String scanId;

  @override
  Future<String> submit(CapturedScan scan) async {
    await Future<void>.delayed(delay);
    return scanId;
  }
}
