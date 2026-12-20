import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/listing.dart';
import '../models/market_user.dart';
import '../services/market_service.dart';

class MarketState extends ChangeNotifier {
  MarketState(this._service, this.user) {
    retryListings();
    unawaited(_saveProfile());
  }

  final MarketService _service;
  final MarketUser user;
  late StreamSubscription<List<Listing>> _listingSubscription;
  bool _listeningToListings = false;
  bool _disposed = false;
  List<Listing>? listings;
  bool listingError = false;
  bool profileError = false;

  bool get canUploadPhotos => _service.canUploadPhotos;

  Future<void> _saveProfile() async {
    try {
      await _service.saveProfile(user);
    } catch (_) {
      if (_disposed) return;
      profileError = true;
      notifyListeners();
    }
  }

  Future<void> retryProfile() async {
    profileError = false;
    notifyListeners();
    await _saveProfile();
  }

  void retryListings() {
    if (_listeningToListings) unawaited(_listingSubscription.cancel());
    _listeningToListings = true;
    listingError = false;
    listings = null;
    _listingSubscription = _service
        .watchListings(user.id)
        .listen(
          (items) {
            listings = items;
            listingError = false;
            notifyListeners();
          },
          onError: (Object error) {
            listingError = true;
            notifyListeners();
          },
        );
    notifyListeners();
  }

  Listing? listing(String id) =>
      listings?.where((item) => item.id == id).firstOrNull;

  String newListingId() => _service.newListingId();
  Future<void> createListing(Listing item) => _service.createListing(item);
  Future<void> updateListing(Listing item) => _service.updateListing(item);
  Future<void> markSold(String id) => _service.markSold(id);
  Future<void> deleteListing(String id) => _service.deleteListing(id);

  Future<String> uploadPhoto(Uint8List bytes, String filename) =>
      _service.uploadPhoto(sellerId: user.id, bytes: bytes, filename: filename);

  @override
  void dispose() {
    _disposed = true;
    unawaited(_listingSubscription.cancel());
    super.dispose();
  }
}
