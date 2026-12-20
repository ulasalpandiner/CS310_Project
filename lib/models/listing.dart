import 'package:cloud_firestore/cloud_firestore.dart';

const listingCategories = [
  'Textbooks',
  'Electronics',
  'Dorm items',
  'Clothing',
];
const listingConditions = ['New', 'Like new', 'Good', 'Fair'];

class Listing {
  Listing({
    required this.id,
    required this.title,
    required this.price,
    required this.description,
    required this.category,
    required this.condition,
    required this.seller,
    required this.sellerId,
    required this.isMine,
    required this.photos,
    this.isSold = false,
    DateTime? postedAt,
  }) : postedAt = postedAt ?? DateTime.now();

  factory Listing.fromMap(
    String id,
    Map<String, dynamic> data,
    String viewerId,
  ) {
    final value = data['price'];
    final sellerId = _string(data['sellerId']);
    final photos = data['photos'];
    final postedAt = data['postedAt'];

    return Listing(
      id: id,
      title: _string(data['title'], 'Untitled listing'),
      price: value is num && value.isFinite ? value.toDouble() : 0,
      description: _string(data['description']),
      category: _string(data['category']),
      condition: _string(data['condition']),
      seller: _string(data['seller'], 'Student'),
      sellerId: sellerId,
      isMine: sellerId.isNotEmpty && sellerId == viewerId,
      photos: photos is List
          ? List.unmodifiable(photos.whereType<String>())
          : const [],
      isSold: data['isSold'] == true,
      postedAt: postedAt is Timestamp
          ? postedAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String id;
  final String title;
  final double price;
  final String description;
  final String category;
  final String condition;
  final String seller;
  final String sellerId;
  final bool isMine;
  final List<String> photos;
  final DateTime postedAt;
  final bool isSold;

  Map<String, dynamic> toMap() => {
    'title': title,
    'price': price,
    'description': description,
    'category': category,
    'condition': condition,
    'seller': seller,
    'sellerId': sellerId,
    'photos': photos,
    'isSold': isSold,
    'postedAt': Timestamp.fromDate(postedAt),
  };

  String get priceLabel {
    if (!price.isFinite || price < 0.01) return 'Price unavailable';
    final digits = price == price.truncateToDouble() ? 0 : 2;
    return 'TRY ${price.toStringAsFixed(digits)}';
  }

  static String _string(Object? value, [String fallback = '']) =>
      value is String ? value : fallback;
}
