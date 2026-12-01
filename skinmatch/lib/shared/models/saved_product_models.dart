class SavedProductItem {
  const SavedProductItem({
    required this.scanId,
    required this.productName,
    required this.result,
    this.brand,
    this.timestamp,
    this.imageUrl,
  });

  final String scanId;
  final String productName;
  final String? brand;
  final String? result;
  final String? timestamp;
  final String? imageUrl;
}
