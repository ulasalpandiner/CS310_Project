import 'dart:async';

import 'package:campus_market/models/chat.dart';
import 'package:campus_market/models/listing.dart';
import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/services/category_preferences.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:flutter_test/flutter_test.dart';

const testUser = MarketUser(
  id: 'alper-test',
  name: 'Test Student',
  email: 'test@sabanciuniv.edu',
  emailVerified: true,
);

class MemoryCategoryPreferences implements CategoryPreferences {
  final values = <String, String>{};
  final writes = <String>[];
  bool failRead = false;
  bool failWrite = false;
  Completer<String?>? pendingRead;

  @override
  Future<String?> read(String userId) async {
    if (failRead) throw StateError('Read failed');
    if (pendingRead != null) return pendingRead!.future;
    return values[userId];
  }

  @override
  Future<void> write(String userId, String category) async {
    if (failWrite) throw StateError('Write failed');
    writes.add(category);
    values[userId] = category;
  }
}

class StreamMarketService extends Fake implements MarketService {
  final changes = StreamController<List<Listing>>.broadcast();
  int watches = 0;

  @override
  Stream<List<Conversation>> watchConversations(String viewerId) =>
      Stream.value(const <Conversation>[]);

  @override
  bool get canUploadPhotos => false;
  @override
  Future<void> saveProfile(MarketUser user) async {}
  @override
  Stream<List<Listing>> watchListings(String viewerId) {
    watches++;
    return changes.stream;
  }
}

Listing testBook({
  String title = 'Calculus book',
  double price = 100,
  String category = 'Textbooks',
  bool sold = false,
  String id = 'book',
}) => Listing(
  id: id,
  title: title,
  price: price,
  description: 'A campus textbook.',
  category: category,
  condition: 'Good',
  seller: testUser.name,
  sellerId: testUser.id,
  isMine: true,
  photos: const [],
  isSold: sold,
);
