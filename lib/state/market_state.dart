import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/chat.dart';
import '../models/listing.dart';
import '../models/market_user.dart';
import '../services/market_service.dart';
import '../services/category_preferences.dart';

enum FeedPreview { live, loading, empty, error }

const demoStatesEnabled = kDebugMode && bool.fromEnvironment('DEMO_STATES');

class MarketState extends ChangeNotifier {
  MarketState(
    this._service,
    this.user, {
    CategoryPreferences? categoryPreferences,
  }) : _preferences = categoryPreferences ?? DeviceCategoryPreferences() {
    unawaited(restoreCategory());
    retryListings();
    retryConversations();
    unawaited(_saveProfile());
  }

  final MarketService _service;
  final MarketUser user;
  late StreamSubscription<List<Listing>> _listingSubscription;
  late StreamSubscription<List<Conversation>> _conversationSubscription;
  bool _listeningToListings = false;
  int _listingRevision = 0;
  bool _disposed = false;
  List<Listing>? _listings;
  bool _listingError = false;
  FeedPreview _preview = FeedPreview.live;
  static const allItems = 'All items';
  final CategoryPreferences _preferences;
  String category = allItems;
  bool categoryRestoring = true;
  String? categoryError;
  bool _categoryReadFailed = false;
  int _categoryRevision = 0;
  Future<void> _categoryWrites = Future.value();

  // Presentation overrides never change the Firestore stream or stored items.
  FeedPreview get preview => _preview;
  bool get feedLoading =>
      _preview == FeedPreview.loading ||
      (_preview == FeedPreview.live && _listings == null && !_listingError);
  bool get listingError => _listingError;
  bool get feedError =>
      _preview == FeedPreview.error ||
      (_preview == FeedPreview.live && _listingError);
  List<Listing>? get listings => _listings;
  bool get feedReady => !feedLoading && !feedError;

  List<Listing> search({
    String query = '',
    double? minPrice,
    double? maxPrice,
  }) {
    if (_preview == FeedPreview.empty) return [];
    final keyword = query.trim().toLowerCase();
    return (_listings ?? const <Listing>[])
        .where(
          (item) =>
              !item.isSold &&
              (category == allItems || item.category == category) &&
              '${item.title} ${item.description}'.toLowerCase().contains(
                keyword,
              ) &&
              (minPrice == null || item.price >= minPrice) &&
              (maxPrice == null || item.price <= maxPrice),
        )
        .toList();
  }

  Future<void> restoreCategory() async {
    if (_disposed) return;
    final revision = ++_categoryRevision;
    categoryRestoring = true;
    categoryError = null;
    notifyListeners();
    try {
      final saved = await _preferences.read(user.id);
      if (_disposed || revision != _categoryRevision) return;
      category = listingCategories.contains(saved) ? saved! : allItems;
      _categoryReadFailed = false;
    } catch (_) {
      if (_disposed || revision != _categoryRevision) return;
      _categoryReadFailed = true;
      categoryError = 'Could not restore your category on this device.';
    } finally {
      if (!_disposed && revision == _categoryRevision) {
        categoryRestoring = false;
        notifyListeners();
      }
    }
  }

  Future<void> selectCategory(String value) {
    if (_disposed || ![allItems, ...listingCategories].contains(value)) {
      return Future.value();
    }
    category = value;
    categoryRestoring = false;
    categoryError = null;
    _categoryReadFailed = false;
    final revision = ++_categoryRevision;
    notifyListeners();
    // Serialize fast taps so the last choice is also the value on disk.
    _categoryWrites = _categoryWrites.then((_) async {
      try {
        await _preferences.write(user.id, value);
        if (!_disposed && revision == _categoryRevision) categoryError = null;
      } catch (_) {
        if (!_disposed && revision == _categoryRevision) {
          categoryError = 'Could not save your category on this device.';
        }
      }
      if (!_disposed) notifyListeners();
    });
    return _categoryWrites;
  }

  Future<void> retryCategory() =>
      _categoryReadFailed ? restoreCategory() : selectCategory(category);

  void previewFeed(FeedPreview value) {
    if (!demoStatesEnabled || _disposed) return;
    _preview = value;
    notifyListeners();
  }

  void refreshFeed() {
    if (_disposed) return;
    _preview = FeedPreview.live;
    retryListings();
  }

  bool _listeningToConversations = false;
  int _conversationRevision = 0;
  List<Conversation>? conversations;
  bool conversationError = false;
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
    if (_disposed) return;
    final revision = ++_listingRevision;
    if (_listeningToListings) unawaited(_listingSubscription.cancel());
    _listeningToListings = true;
    _listingError = false;
    _listings = null;
    _listingSubscription = _service
        .watchListings(user.id)
        .listen(
          (items) {
            if (_disposed || revision != _listingRevision) return;
            _listings = List.unmodifiable(items);
            _listingError = false;
            notifyListeners();
          },
          onError: (Object error) {
            if (_disposed || revision != _listingRevision) return;
            _listingError = true;
            notifyListeners();
          },
        );
    notifyListeners();
  }

  void retryConversations() {
    if (_disposed) return;
    final revision = ++_conversationRevision;
    if (_listeningToConversations) {
      unawaited(_conversationSubscription.cancel());
    }
    _listeningToConversations = true;
    conversationError = false;
    conversations = null;
    _conversationSubscription = _service
        .watchConversations(user.id)
        .listen(
          (items) {
            if (_disposed || revision != _conversationRevision) return;
            conversations = List.unmodifiable(items);
            conversationError = false;
            notifyListeners();
          },
          onError: (Object error) {
            if (_disposed || revision != _conversationRevision) return;
            conversationError = true;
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

  Future<Conversation> openConversation(Listing listing) => _service
      .openConversation(listing, buyerId: user.id, buyerName: user.name);

  Stream<List<ChatMessage>> watchMessages(String id) =>
      _service.watchMessages(id);

  Future<void> sendMessage(Conversation conversation, String text) =>
      _service.sendMessage(conversation, senderId: user.id, text: text);

  @override
  void dispose() {
    _disposed = true;
    unawaited(_listingSubscription.cancel());
    unawaited(_conversationSubscription.cancel());
    super.dispose();
  }
}
