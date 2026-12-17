import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../../shared/models/product_catalog_models.dart';
import '../../shared/models/saved_product_models.dart';
import '../../shared/models/skinmatch_models.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Analisis di server belum selesai. Bukan kegagalan: pemanggil cukup mencoba
/// lagi beberapa saat kemudian.
class ScanProcessingException implements Exception {
  const ScanProcessingException();

  @override
  String toString() => 'Analisis masih berjalan.';
}

/// Gambar tidak memuat daftar bahan INCI. Bukan kegagalan sistem: pengguna
/// perlu memindai ulang pada bagian komposisi produk.
class ScanInvalidException implements Exception {
  const ScanInvalidException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ScanHistoryDeletionResult {
  const ScanHistoryDeletionResult({
    required this.deletedScans,
    required this.retainedSavedScans,
    required this.imageCleanupFailures,
  });

  final int deletedScans;
  final int retainedSavedScans;
  final int imageCleanupFailures;
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient();
  ref.onDispose(client.close);
  return client;
});

class ApiClient {
  ApiClient({
    http.Client? client,
    FlutterSecureStorage? storage,
    String? baseUrl,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage(),
       baseUrl = baseUrl ?? _defaultBaseUrl;

  static const _tokenKey = 'skinmatch_access_token';
  static const _configuredBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get _defaultBaseUrl {
    if (_configuredBaseUrl.isNotEmpty) return _configuredBaseUrl;
    if (kIsWeb) return 'http://localhost:8000';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'http://10.0.2.2:8000',
      _ => 'http://localhost:8000',
    };
  }

  final http.Client _client;
  final FlutterSecureStorage _storage;
  final String baseUrl;

  Uri _uri(String path) =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}$path');

  Future<String> _authToken() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Sesi berakhir. Silakan masuk kembali.',
        statusCode: 401,
      );
    }
    return token;
  }

  Future<Map<String, String>> _headers({bool authenticated = false}) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (authenticated) {
      headers['Authorization'] = 'Bearer ${await _authToken()}';
    }
    return headers;
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'Respons server tidak valid (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        'Format respons server tidak dikenali.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded['detail'] ?? decoded['message'];
      final message = detail is String
          ? detail
          : detail is List && detail.isNotEmpty
          ? (detail.first is Map
                ? detail.first['msg']?.toString()
                : detail.first.toString())
          : null;
      throw ApiException(
        message ?? 'Permintaan gagal (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    bool authenticated = false,
  }) async {
    final headers = await _headers(authenticated: authenticated);
    if (body != null) headers['Content-Type'] = 'application/json';
    final request = http.Request(method, _uri(path))..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);

    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 10));
      final response = await http.Response.fromStream(streamed);
      return _decodeResponse(response);
    } on SocketException {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    }
  }

  Map<String, dynamic> _responseData(Map<String, dynamic> response) {
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const ApiException('Data pada respons server tidak ditemukan.');
    }
    return data;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    final data = _responseData(response);
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Server tidak mengembalikan token autentikasi.');
    }
    await _storage.write(key: _tokenKey, value: token);
    return data;
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final response = await _request(
      'POST',
      '/api/auth/register',
      body: {
        'name': name,
        'email': email,
        'password': password,
        'confirm_password': confirmPassword,
      },
    );
    final data = _responseData(response);
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Server tidak mengembalikan token autentikasi.');
    }
    await _storage.write(key: _tokenKey, value: token);
    return data;
  }

  Future<void> logout() => _storage.delete(key: _tokenKey);

  Future<bool> hasSession() async {
    final token = await _storage.read(key: _tokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _request('GET', '/api/profile', authenticated: true);
    return _responseData(response);
  }

  Future<ProductCatalogPage> searchCatalogProducts({
    String keyword = '',
    String searchIn = 'all',
    ProductSearchFilters filters = const ProductSearchFilters(),
    String sortBy = 'name',
    int limit = 50,
    int offset = 0,
  }) async {
    final queryParameters = <String, String>{
      'search_in': searchIn,
      'sort_by': sortBy,
      'limit': '$limit',
      'offset': '$offset',
      if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
      if (filters.categories.isNotEmpty)
        'categories': (filters.categories.toList()..sort()).join(','),
      if (filters.brands.isNotEmpty)
        'brands': (filters.brands.toList()..sort()).join(','),
      if (filters.priceEnabled && filters.minimumPrice != null)
        'min_price': '${filters.minimumPrice}',
      if (filters.priceEnabled && filters.maximumPrice != null)
        'max_price': '${filters.maximumPrice}',
      if (filters.includeIngredients.isNotEmpty)
        'include_ingredients': filters.includeIngredients.join(','),
      if (filters.excludeIngredients.isNotEmpty)
        'exclude_ingredients': filters.excludeIngredients.join(','),
    };
    final uri = _uri('/api/search/products')
        .replace(queryParameters: queryParameters);
    final data = _responseData(await _getJson(uri));
    final rawProducts = data['products'];
    final rawPagination = data['pagination'];
    if (rawProducts is! List || rawPagination is! Map<String, dynamic>) {
      throw const ApiException(
        'Hasil pencarian produk dari server tidak valid.',
      );
    }

    final products = rawProducts.map((rawProduct) {
      if (rawProduct is! Map<String, dynamic>) {
        throw const ApiException('Data produk dari server tidak valid.');
      }
      final id = rawProduct['id'];
      final name = rawProduct['name'];
      final brand = rawProduct['brand'];
      final category = rawProduct['category'];
      final categorySlug = rawProduct['category_slug'];
      final rawIngredients = rawProduct['ingredients'];
      final price = rawProduct['price'];
      if (id is! num ||
          name is! String ||
          brand is! String ||
          category is! String ||
          categorySlug is! String ||
          (rawIngredients != null && rawIngredients is! List) ||
          (rawIngredients is List &&
              rawIngredients.any((ingredient) => ingredient is! String)) ||
          (price != null && price is! num)) {
        throw const ApiException('Data produk dari server tidak valid.');
      }
      final ingredients = rawIngredients is List
          ? rawIngredients.cast<String>()
          : const <String>[];
      return ProductCatalogItem(
        id: id.toInt(),
        name: name,
        brand: brand,
        category: category,
        categorySlug: categorySlug,
        ingredients: ingredients,
        bpomNumber: rawProduct['bpom_number']?.toString(),
        price: price is num ? price.toDouble() : null,
        imageUrl: _absoluteUrl(rawProduct['image_url']?.toString()),
      );
    }).toList();

    final total = rawPagination['total'];
    final responseOffset = rawPagination['offset'];
    final hasMore = rawPagination['has_more'];
    if (total is! num || responseOffset is! num || hasMore is! bool) {
      throw const ApiException('Halaman hasil produk dari server tidak valid.');
    }
    return ProductCatalogPage(
      products: products,
      total: total.toInt(),
      offset: responseOffset.toInt(),
      hasMore: hasMore,
    );
  }

  Future<List<ProductCategoryOption>> getProductCategories() async {
    final data = _responseData(await _request('GET', '/api/search/categories'));
    final rawCategories = data['categories'];
    if (rawCategories is! List) {
      throw const ApiException(
        'Daftar kategori produk dari server tidak valid.',
      );
    }
    return rawCategories.map((rawCategory) {
      if (rawCategory is! Map<String, dynamic>) {
        throw const ApiException(
          'Data kategori produk dari server tidak valid.',
        );
      }
      final name = rawCategory['name'];
      final slug = rawCategory['slug'];
      if (name is! String || slug is! String) {
        throw const ApiException(
          'Data kategori produk dari server tidak valid.',
        );
      }
      return ProductCategoryOption(name: name, slug: slug);
    }).toList();
  }

  Future<List<String>> getProductBrands() async {
    final data = _responseData(await _request('GET', '/api/search/brands'));
    final rawBrands = data['brands'];
    if (rawBrands is! List || rawBrands.any((brand) => brand is! String)) {
      throw const ApiException('Daftar merek produk dari server tidak valid.');
    }
    return rawBrands.cast<String>();
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: await _headers())
          .timeout(const Duration(seconds: 10));
      return _decodeResponse(response);
    } on SocketException {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    }
  }

  Future<Map<String, dynamic>> completeProfileSetup({
    required String name,
    required String skinType,
    required String ageRange,
    required String biologicalSex,
  }) async {
    final response = await _request(
      'PUT',
      '/api/profile',
      authenticated: true,
      body: {
        'name': name.trim(),
        'skin_type': skinType,
        'age_range': ageRange,
        'biological_sex': biologicalSex,
      },
    );
    return _responseData(response);
  }

  Future<Map<String, dynamic>> updateSkinType({
    required String skinType,
  }) async {
    final response = await _request(
      'PUT',
      '/api/profile',
      authenticated: true,
      body: {'skin_type': skinType},
    );
    return _responseData(response);
  }

  Future<Map<String, dynamic>> uploadScan(
    XFile image, {
    String? productName,
  }) async {
    final normalizedProductName = productName?.trim();
    if (normalizedProductName != null && normalizedProductName.length > 150) {
      throw const ApiException('Nama produk maksimal 150 karakter.');
    }

    final bytes = await image.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      throw const ApiException('Ukuran gambar terlalu besar. Maksimal 2MB.');
    }

    final contentType = _imageContentType(image.name);
    final request = http.MultipartRequest('POST', _uri('/api/scans'))
      ..headers.addAll(await _headers(authenticated: true))
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          bytes,
          filename: image.name,
          contentType: contentType,
        ),
      );
    if (normalizedProductName != null && normalizedProductName.isNotEmpty) {
      request.fields['product_name'] = normalizedProductName;
    }
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      return _responseData(_decodeResponse(response));
    } on SocketException {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on http.ClientException {
      throw const ApiException(
        'Gagal terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on TimeoutException {
      throw const ApiException('Unggah gambar terlalu lama. Coba lagi.');
    }
  }

  Future<String> analyzeCatalogProduct(int productId) async {
    final response = await _request(
      'POST',
      '/api/scans/from-product/$productId',
      authenticated: true,
    );
    final scanId = _responseData(response)['scan_id'];
    if (scanId is! num) {
      throw const ApiException(
        'ID hasil analisis produk dari server tidak valid.',
      );
    }
    return scanId.toInt().toString();
  }

  MediaType _imageContentType(String name) {
    final extension = name.split('.').last.toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
      'png' => MediaType('image', 'png'),
      'webp' => MediaType('image', 'webp'),
      _ => throw const ApiException(
        'Format gambar tidak didukung. Pilih JPG, PNG, atau WEBP.',
      ),
    };
  }

  Future<List<ProductHistoryItem>> getScanHistory() async {
    final response = await _request('GET', '/api/scans', authenticated: true);
    final scans = _responseData(response)['scans'];
    if (scans is! List) {
      throw const ApiException('Daftar riwayat dari server tidak valid.');
    }
    return scans.map((scan) {
      if (scan is! Map<String, dynamic>) {
        throw const ApiException('Data riwayat dari server tidak valid.');
      }
      return _historyItem(scan);
    }).toList();
  }

  Future<ScanHistoryDeletionResult> deleteScanHistory() async {
    final response = await _request(
      'DELETE',
      '/api/scans/history',
      authenticated: true,
    );
    final data = _responseData(response);
    final deletedScans = data['deleted_scans'];
    final retainedSavedScans = data['retained_saved_scans'];
    final imageCleanupFailures = data['image_cleanup_failures'];
    if (deletedScans is! num ||
        retainedSavedScans is! num ||
        imageCleanupFailures is! num) {
      throw const ApiException(
        'Ringkasan penghapusan riwayat dari server tidak valid.',
      );
    }
    return ScanHistoryDeletionResult(
      deletedScans: deletedScans.toInt(),
      retainedSavedScans: retainedSavedScans.toInt(),
      imageCleanupFailures: imageCleanupFailures.toInt(),
    );
  }

  Future<int> deleteAccount({required String password}) async {
    final response = await _request(
      'DELETE',
      '/api/auth/account',
      authenticated: true,
      body: {'password': password},
    );
    final data = _responseData(response);
    final deleted = data['deleted'];
    final imageCleanupFailures = data['image_cleanup_failures'];
    if (deleted != true || imageCleanupFailures is! num) {
      throw const ApiException(
        'Konfirmasi penghapusan akun dari server tidak valid.',
      );
    }
    await logout();
    return imageCleanupFailures.toInt();
  }

  Future<List<SavedProductItem>> getSavedProducts() async {
    final response = await _request(
      'GET',
      '/api/saved-products',
      authenticated: true,
    );
    final products = _responseData(response)['saved_products'];
    if (products is! List) {
      throw const ApiException(
        'Daftar produk tersimpan dari server tidak valid.',
      );
    }

    return products.map((product) {
      if (product is! Map<String, dynamic>) {
        throw const ApiException(
          'Data produk tersimpan dari server tidak valid.',
        );
      }
      final scanId = product['scan_id'];
      final productName = product['product_name'];
      final brand = product['brand'];
      final result = product['result'];
      final timestamp = product['timestamp'];
      final thumbnailUrl = product['thumbnail_url'];
      if (scanId is! num ||
          productName is! String ||
          (brand != null && brand is! String) ||
          (result != null && result is! String) ||
          (timestamp != null && timestamp is! String) ||
          (thumbnailUrl != null && thumbnailUrl is! String)) {
        throw const ApiException(
          'Data produk tersimpan dari server tidak valid.',
        );
      }
      return SavedProductItem(
        scanId: scanId.toInt().toString(),
        productName: productName,
        brand: brand is String ? brand : null,
        result: result is String ? result : null,
        timestamp: timestamp is String ? _formatTimestamp(timestamp) : null,
        imageUrl: _absoluteUrl(thumbnailUrl is String ? thumbnailUrl : null),
      );
    }).toList();
  }

  Future<void> saveProduct(String scanId) async {
    await _request('POST', '/api/saved-products/$scanId', authenticated: true);
  }

  Future<void> removeSavedProduct(String scanId) async {
    await _request(
      'DELETE',
      '/api/saved-products/$scanId',
      authenticated: true,
    );
  }

  Future<void> deleteScanReview({required String scanId}) async {
    await _request('DELETE', '/api/scans/$scanId/review', authenticated: true);
  }

  ProductHistoryItem _historyItem(Map<String, dynamic> scan) {
    final id = scan['scan_id']?.toString();
    if (id == null) {
      throw const ApiException('ID scan tidak ditemukan pada riwayat.');
    }
    ProductReview? review;
    final rawReview = scan['review'];
    if (rawReview != null) {
      if (rawReview is! Map<String, dynamic>) {
        throw const ApiException('Data ulasan dari server tidak valid.');
      }
      final rating = rawReview['rating'];
      final verdict = rawReview['verdict'];
      final reviewedAt = rawReview['reviewed_at'];
      if (rating is! num || verdict is! String || reviewedAt is! String) {
        throw const ApiException('Data ulasan dari server tidak valid.');
      }
      review = ProductReview(
        rating: rating.toDouble(),
        userNotes: rawReview['comment']?.toString() ?? '',
        confirmedMatch: verdict.trim().toLowerCase() == 'cocok',
        reviewedAt: reviewedAt,
      );
    }
    final result = _suitabilityVerdict(scan['result']);
    final timestamp = scan['timestamp']?.toString() ?? '';
    final resultModel = ScanAnalysisResult(
      scanId: id,
      userId: '',
      timestamp: _formatTimestamp(timestamp),
      brand: scan['brand']?.toString() ?? 'SkinMatch',
      productName: scan['product_name']?.toString() ?? 'Hasil pindai #$id',
      imageUrl: _absoluteUrl(scan['thumbnail_url']?.toString()),
      verdict: result,
      comedogenicScale: 'Belum tersedia',
      formulaPh: 'Belum tersedia',
      routineRecommendation: result.label,
      ingredients: const [],
      fromCatalog: scan['source'] == 'catalog',
      isSaved: scan['is_saved'] == true,
    );
    return ProductHistoryItem(
      historyId: id,
      scanResult: resultModel,
      trialStatus: review == null
          ? TrialStatus.unreviewed
          : review.confirmedMatch
          ? TrialStatus.completedSuccess
          : TrialStatus.triggeredBreakout,
      aiFeedbackApplied: false,
      review: review,
    );
  }

  Future<void> saveScanReview({
    required String scanId,
    required int rating,
    required bool cocok,
    required String comment,
  }) async {
    await _request(
      'PUT',
      '/api/scans/$scanId/review',
      authenticated: true,
      body: {
        'rating': rating,
        'verdict': cocok ? 'cocok' : 'tidak_cocok',
        'comment': comment.trim().isEmpty ? null : comment.trim(),
      },
    );
  }

  Future<ScanAnalysisResult> getScanDetail(String scanId) async {
    final response = await _request(
      'GET',
      '/api/scans/$scanId',
      authenticated: true,
    );
    final data = _responseData(response);

    // Analisis berjalan asinkron di server: `processing` berarti hasil belum
    // ada, bukan error. Pemanggil (scanDetailProvider) akan mencoba lagi.
    final scanStatus = data['status']?.toString();
    if (scanStatus == 'processing') {
      throw const ScanProcessingException();
    }
    // Server menolak gambar yang tidak memuat daftar bahan INCI. Baris ini
    // tidak masuk riwayat, jadi jangan diteruskan ke parsing klasifikasi.
    if (scanStatus == 'invalid') {
      throw ScanInvalidException(
        data['message']?.toString() ??
            'Daftar bahan INCI tidak ditemukan pada gambar. Silakan pindai '
                'ulang pada bagian komposisi produk.',
      );
    }
    if (scanStatus == 'failed') {
      debugPrint('Analisis scan $scanId gagal: ${data['error']}');
      throw const ApiException('Analisis gambar gagal. Silakan pindai ulang.');
    }

    final rawClassification = data['classification'];
    if (rawClassification is! Map<String, dynamic>) {
      throw const ApiException('Data klasifikasi pada hasil scan tidak valid.');
    }
    final classification = rawClassification;
    final analysis = _asMap(classification['ingredients_analysis']);
    final ingredients = <IngredientItem>[];
    for (final category in IngredientSafetyCategory.values) {
      final key = switch (category) {
        IngredientSafetyCategory.hero => 'hero',
        IngredientSafetyCategory.safeCarrier => 'safe',
        IngredientSafetyCategory.warning => 'risky',
        IngredientSafetyCategory.irritant => 'irritants',
        IngredientSafetyCategory.unknown => 'unknown',
      };
      final items = analysis[key];
      if (items is! List) continue;
      for (final rawIngredient in items) {
        if (rawIngredient is! Map<String, dynamic>) continue;
        final name = rawIngredient['name']?.toString() ?? 'Bahan tidak dikenal';
        ingredients.add(
          IngredientItem(
            id: name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'),
            inciName: name,
            cleanName: name,
            category: category,
            comedogenicRating: 0,
            irritancyRating: 0,
            functionDescription:
                rawIngredient['function']?.toString() ??
                'Belum dievaluasi oleh model analisis.',
          ),
        );
      }
    }
    if (ingredients.isEmpty) {
      // Server hanya mengirim status `ready` bila daftar bahan lolos validasi,
      // sehingga tidak ada alasan menampilkan potongan `raw_text` sebagai
      // bahan. Teks acak di sini justru menyesatkan pengguna.
      debugPrint(
        'Scan $scanId tidak membawa bahan yang dikenali pada klasifikasi.',
      );
    }

    final result = _suitabilityVerdict(
      classification['result'],
      band: classification['band']?.toString(),
    );
    final warnings = classification['warnings'];
    final visibleWarnings = warnings is List
        ? warnings
              .map((w) => w.toString())
              .where(
                (w) => w.isNotEmpty && w != 'Analisis memakai komposisi bahan dari data katalog produk.',
              )
              .toList()
        : const <String>[];
    return ScanAnalysisResult(
      scanId: data['scan_id']?.toString() ?? scanId,
      userId: data['user_id']?.toString() ?? '',
      timestamp: _formatTimestamp(data['timestamp']?.toString() ?? ''),
      productName: data['product_name']?.toString() ?? 'Hasil pindai #$scanId',
      brand: data['brand']?.toString() ?? 'SkinMatch',
      imageUrl: _absoluteUrl(data['image_url']?.toString()),
      verdict: result,
      comedogenicScale: 'Belum tersedia',
      formulaPh: 'Belum tersedia',
      keyWarning: visibleWarnings.isNotEmpty
          ? visibleWarnings.join(', ')
          : null,
      routineRecommendation:
          classification['recommendations']?.toString() ??
          classification['explanation']?.toString() ??
          'Hasil klasifikasi: ${result.label}.',
      ingredients: ingredients,
      fromCatalog: data['source'] == 'catalog',
      isSaved: data['is_saved'] == true,
    );
  }

  SuitabilityVerdict _suitabilityVerdict(dynamic value, {String? band}) {
    final normalizedBand = band?.trim().toLowerCase();
    return switch (value?.toString().trim().toLowerCase()) {
      'cocok' when normalizedBand == 'perlu_perhatian' =>
        SuitabilityVerdict.perluPerhatian,
      'cocok' => SuitabilityVerdict.cocok,
      'sangat_tidak_cocok' || 'sangat tidak dianjurkan' =>
        SuitabilityVerdict.sangatTidakCocok,
      'tidak_cocok' || 'tidak cocok' => SuitabilityVerdict.tidakCocok,
      _ => throw const ApiException(
        'Hasil kecocokan produk dari server tidak valid.',
      ),
    };
  }

  String _formatTimestamp(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value.isEmpty ? 'Waktu tidak tersedia' : value;
    final local = date.toLocal();
    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year} '
        '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  String? _absoluteUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    final uri = Uri.tryParse(path);
    if (uri?.hasScheme == true) {
      // URL absolut yang tersimpan dengan host loopback (mis. hasil seeding di
      // komputer pengembang) tidak terjangkau dari perangkat fisik. Arahkan
      // ulang ke host backend yang sedang dipakai aplikasi.
      const loopbackHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
      final base = Uri.parse(baseUrl);
      if (loopbackHosts.contains(uri!.host) && uri.host != base.host) {
        final normalized = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
        return _uri(normalized.startsWith('/') ? normalized : '/$normalized')
            .toString();
      }
      return path;
    }
    return _uri(path.startsWith('/') ? path : '/$path').toString();
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    return const {};
  }

  void close() => _client.close();
}

final scanHistoryProvider = FutureProvider<List<ProductHistoryItem>>((ref) {
  return ref.watch(apiClientProvider).getScanHistory();
});

/// Polling hasil scan.
///
/// `POST /api/scans` membalas sebelum OCR selesai, jadi provider ini menunggu
/// sampai server menyatakan hasil siap. Selama menunggu, provider tetap berada
/// di state `loading` sehingga layar hasil cukup menampilkan indikator proses
/// tanpa perlu timer sendiri.
final scanDetailProvider = FutureProvider.autoDispose
    .family<ScanAnalysisResult, String>((ref, scanId) async {
      final client = ref.watch(apiClientProvider);

      var disposed = false;
      ref.onDispose(() => disposed = true);

      const interval = Duration(milliseconds: 250);
      // ~60 detik: cukup untuk OCR pada perangkat lambat, tetapi tidak
      // menggantung selamanya bila worker gagal tanpa memperbarui status.
      const maxAttempts = 240;
      // Koneksi HP bisa putus sesaat saat polling; jangan langsung menyerah.
      const maxNetworkFailures = 3;
      var networkFailures = 0;

      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        if (disposed) throw const ScanProcessingException();
        try {
          return await client.getScanDetail(scanId);
        } on ScanProcessingException {
          networkFailures = 0;
          if (attempt + 1 >= maxAttempts) break;
          await Future<void>.delayed(interval);
        } on ApiException catch (error) {
          // statusCode null = gagal koneksi, bukan balasan HTTP dari server.
          if (error.statusCode != null ||
              networkFailures + 1 >= maxNetworkFailures) {
            rethrow;
          }
          networkFailures++;
          await Future<void>.delayed(interval);
        }
      }

      throw const ApiException(
        'Analisis memakan waktu terlalu lama. Silakan coba lagi.',
      );
    });
final savedProductsProvider =
    FutureProvider.autoDispose<List<SavedProductItem>>((ref) {
      return ref.watch(apiClientProvider).getSavedProducts();
    });
