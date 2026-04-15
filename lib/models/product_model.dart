class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    required this.price,
    required this.description,
    this.imageUrl,
    this.imageAssetPath,
  });

  final String id;
  final String name;
  final int price;
  final String description;
  final String? imageUrl;
  final String? imageAssetPath;

  String get formattedPrice => '₹$price';

  static const List<ProductModel> nfcProducts = <ProductModel>[
    ProductModel(
      id: 'plain_nfc_card',
      name: 'Plain NFC Card',
      price: 199,
      description: 'Minimal everyday card with instant tap sharing.',
      imageAssetPath: 'assets/images/nfc_plain_card.jpeg',
    ),
    ProductModel(
      id: 'wooden_nfc_card',
      name: 'Wooden NFC Card',
      price: 399,
      description: 'Warm natural finish with a premium handcrafted feel.',
      imageAssetPath: 'assets/images/nfc_wood_card.jpeg',
    ),
    ProductModel(
      id: 'designer_nfc_card',
      name: 'Designer NFC Card',
      price: 599,
      description: 'Bold signature style made for memorable first impressions.',
      imageUrl:
          'https://images.unsplash.com/photo-1545239351-1141bd82e8a6?auto=format&fit=crop&w=900&q=80',
    ),
  ];
}
