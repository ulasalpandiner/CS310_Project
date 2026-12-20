import 'package:campus_market/models/listing.dart';
import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/services/firebase_setup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reading incomplete records never grants access or ownership', () {
    final user = MarketUser.fromMap('id', {
      'email': null,
      'name': 20,
      'emailVerified': 'true',
      'photoUrl': false,
    });
    expect(user.isCampusMember, isFalse);
    expect(user.photoUrl, isNull);
    final listing = Listing.fromMap('a', {
      'sellerId': null,
      'title': null,
      'price': double.nan,
      'isSold': null,
      'photos': [null, 'photo', 1],
    }, '');
    expect(listing.isMine, isFalse);
    expect(listing.isSold, isFalse);
    expect(listing.priceLabel, 'Price unavailable');
    expect(listing.title, 'Untitled listing');
    expect(listing.photos, ['photo']);
    expect(listing.postedAt.millisecondsSinceEpoch, 0);
  });

  test('ownership comes from the viewer UID and never from a stored flag', () {
    const seller = MarketUser(
      id: 'owner',
      name: 'Student',
      email: 'student@sabanciuniv.edu',
      emailVerified: true,
    );
    final profile = MarketUser.fromMap(seller.id, seller.toMap());
    expect(profile.name, seller.name);
    expect(profile.isCampusMember, isTrue);
    final listing = Listing(
      id: 'item',
      title: 'Lab book',
      category: 'Textbooks',
      condition: 'Good',
      description: 'Available at the library.',
      seller: profile.name,
      sellerId: profile.id,
      isMine: true,
      price: 125.50,
      postedAt: DateTime.utc(2026, 10, 1),
      photos: const [],
    );
    final data = listing.toMap();
    expect(data.containsKey('isMine'), isFalse);
    final restored = Listing.fromMap(listing.id, data, seller.id);
    expect(restored.isMine, isTrue);
    expect(restored.toMap(), data);
    expect(restored.priceLabel, 'TRY 125.50');
    expect(
      Listing.fromMap('item', {...data, 'isMine': true}, 'other').isMine,
      isFalse,
    );
  });

  test('reject unrelated photo hosts and handle local Storage downloads', () {
    expect(resolveListingPhoto('https://example.invalid/photo'), isEmpty);
    expect(resolveListingPhoto('http://localhost:9199/other'), isEmpty);
    const source =
        'http://localhost:9199/v0/b/demo-campusmarket-step3.appspot.com/o/listing-photos%2Fowner%2Fphoto.jpg?alt=media';
    expect(Uri.parse(resolveListingPhoto(source)).host, firebaseEmulatorHost);
    expect(
      resolveListingPhoto(source.replaceFirst('photo.jpg', '%FF.jpg')),
      isEmpty,
    );
  });
}
