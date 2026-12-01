import 'dart:io';

import 'package:flutter/foundation.dart';

/// Batas ukuran file yang diterima backend (`POST /api/scans`).
const int kMaxUploadBytes = 2 * 1024 * 1024;

/// Sisi pendek maksimum gambar yang dikirim ke backend.
///
/// Backend memakai batas yang sama sebelum OCR, jadi foto kamera (1080x1920)
/// tidak diperkecil dua kali. Nilai ini terutama memotong foto galeri yang
/// bisa 4000x3000: teks INCI tetap terbaca, tetapi jumlah piksel yang diproses
/// turun drastis sehingga OCR jauh lebih cepat.
const int kDefaultImageShortSide = 1080;

/// Tahapan layar pemindai.
enum ScannerStage {
  booting,
  ready,
  capturing,
  compressing,
  naming,
  analyzing,
  permissionDenied,
  permissionPermanentlyDenied,
  cameraUnavailable,
  failure,
}

/// Asal gambar yang sedang diproses.
enum ScanSource { camera, gallery }

/// Kode kegagalan yang bisa ditampilkan ke pengguna.
enum ScannerErrorCode {
  permissionDenied,
  permissionPermanentlyDenied,
  cameraUnavailable,
  torchUnavailable,
  captureFailed,
  compressionFailed,
  imageTooLarge,
  analysisFailed,
  analysisUnavailable,
  unknown,
}

/// Kegagalan pada lapisan scanner, lengkap dengan pesan siap tampil.
@immutable
class ScannerFailure implements Exception {
  const ScannerFailure(this.code, [this.detail]);

  final ScannerErrorCode code;

  /// Detail teknis untuk log; jangan tampilkan langsung ke pengguna.
  final String? detail;

  String get userMessage {
    switch (code) {
      case ScannerErrorCode.permissionDenied:
        return 'Izin kamera diperlukan untuk memindai label.';
      case ScannerErrorCode.permissionPermanentlyDenied:
        return 'Izin kamera ditolak. Aktifkan lewat Pengaturan aplikasi.';
      case ScannerErrorCode.cameraUnavailable:
        return 'Kamera tidak tersedia di perangkat ini.';
      case ScannerErrorCode.torchUnavailable:
        return 'Flash tidak tersedia di perangkat ini.';
      case ScannerErrorCode.captureFailed:
        return 'Gagal mengambil foto. Silakan coba lagi.';
      case ScannerErrorCode.compressionFailed:
        return 'Gagal memproses gambar. Silakan coba lagi.';
      case ScannerErrorCode.imageTooLarge:
        return 'Ukuran gambar terlalu besar. Silakan ambil ulang foto.';
      case ScannerErrorCode.analysisFailed:
        return 'Gagal menganalisis gambar. Silakan coba lagi.';
      case ScannerErrorCode.analysisUnavailable:
        return 'Model analisis masih disiapkan di server. Coba lagi sebentar lagi.';
      case ScannerErrorCode.unknown:
        return 'Terjadi kesalahan. Silakan coba lagi.';
    }
  }

  @override
  String toString() => 'ScannerFailure(${code.name}, detail: $detail)';
}

/// Hasil capture/kompresi yang siap dianalisis.
@immutable
class CapturedScan {
  const CapturedScan({
    required this.file,
    required this.byteSize,
    required this.source,
    this.productName,
  });

  final File file;
  final int byteSize;
  final ScanSource source;
  final String? productName;

  bool get isWithinUploadLimit => byteSize <= kMaxUploadBytes;

  CapturedScan copyWith({String? productName}) => CapturedScan(
    file: file,
    byteSize: byteSize,
    source: source,
    productName: productName ?? this.productName,
  );
}

/// Hasil satu aksi scan: sukses (dengan `scanId`) atau gagal.
@immutable
class ScanOutcome {
  const ScanOutcome.success(String this.scanId) : failure = null;

  const ScanOutcome.failed(ScannerFailure this.failure) : scanId = null;

  final String? scanId;
  final ScannerFailure? failure;

  bool get isSuccess => scanId != null;
}
