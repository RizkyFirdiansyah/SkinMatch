import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import 'scanner_models.dart';

/// Mengirim gambar dan metadata scan ke backend `POST /api/scans`.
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
      throw ScannerFailure(ScannerErrorCode.analysisFailed, error.message);
    }
  }
}
