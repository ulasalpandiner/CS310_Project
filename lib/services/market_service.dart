import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/chat.dart';
import '../models/listing.dart';
import '../models/market_user.dart';

class MarketService {
  MarketService(
    this._firestore,
    this._storage, {
    Duration initialReadTimeout = const Duration(seconds: 10),
  }) : _initialReadTimeout = initialReadTimeout;

  final FirebaseFirestore _firestore;
  final FirebaseStorage? _storage;
  final Duration _initialReadTimeout;
  static const _writeTimeout = Duration(seconds: 15);
  // One unconfirmed draft per sender and conversation. Never store it on disk.
  final _pendingMessages = <(String, String), ChatMessage>{};

  bool get canUploadPhotos => _storage != null;

  CollectionReference<Map<String, dynamic>> get _listings =>
      _firestore.collection('listings');

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('conversations');

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  Future<void> saveProfile(MarketUser user) => _users
      .doc(user.id)
      .set(user.toMap(), SetOptions(merge: true))
      .timeout(_writeTimeout);

  Future<MarketUser?> getProfile(String uid) async {
    final document = await _users
        .doc(uid)
        .get(const GetOptions(source: Source.server));
    final data = document.data();
    return data == null ? null : MarketUser.fromMap(document.id, data);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _serverSnapshots(
    Query<Map<String, dynamic>> query,
  ) => Stream.multi((controller) {
    final firstResponse = Timer(_initialReadTimeout, () {
      controller.addError(
        TimeoutException('Firestore did not respond.', _initialReadTimeout),
      );
    });
    final subscription = query
        .snapshots(includeMetadataChanges: true)
        .listen(
          (snapshot) {
            // Only a confirmed server snapshot may reach a signed-in user.
            if (snapshot.metadata.isFromCache ||
                snapshot.metadata.hasPendingWrites) {
              return;
            }
            firstResponse.cancel();
            controller.add(snapshot);
          },
          onError: (Object error, StackTrace stackTrace) {
            firstResponse.cancel();
            controller.addError(error, stackTrace);
          },
          onDone: () {
            if (firstResponse.isActive) {
              controller.addError(
                StateError('Firestore closed before the first response.'),
              );
            }
            firstResponse.cancel();
            unawaited(controller.close());
          },
        );
    controller.onCancel = () {
      firstResponse.cancel();
      return subscription.cancel();
    };
  }, isBroadcast: true);

  Stream<List<Listing>> watchListings(String viewerId) =>
      _serverSnapshots(
        _listings.where(
          Filter.or(
            Filter('isSold', isEqualTo: false),
            Filter('sellerId', isEqualTo: viewerId),
          ),
        ),
      ).map(
        (snapshot) =>
            snapshot.docs
                .map((doc) => Listing.fromMap(doc.id, doc.data(), viewerId))
                .toList()
              ..sort(
                (first, second) => second.postedAt.compareTo(first.postedAt),
              ),
      );

  String newListingId() => _listings.doc().id;

  // Use an online transaction rather than silently queuing an offline sale.
  // A timeout bounds the wait in the UI. It cannot revoke a sent commit.
  Future<void> _writeListing(void Function(Transaction) write) async {
    try {
      await _firestore
          .runTransaction<void>(
            (transaction) async {
              write(transaction);
            },
            timeout: _writeTimeout,
            maxAttempts: 1,
          )
          .timeout(_writeTimeout);
    } on FirebaseException catch (error) {
      if (error.code == 'deadline-exceeded') {
        throw TimeoutException('Listing write not confirmed.', _writeTimeout);
      }
      rethrow;
    }
  }

  Future<void> createListing(Listing draft) {
    final id = draft.id.isEmpty ? newListingId() : draft.id;
    return _writeListing(
      (transaction) => transaction.set(_listings.doc(id), {
        ...draft.toMap(),
        'postedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  Future<void> updateListing(Listing listing) {
    final changes = listing.toMap()
      ..remove('sellerId')
      ..remove('seller')
      ..remove('postedAt')
      ..remove('isSold');
    return _writeListing(
      (transaction) => transaction.update(_listings.doc(listing.id), changes),
    );
  }

  Future<void> markSold(String id) => _writeListing(
    (transaction) => transaction.update(_listings.doc(id), {'isSold': true}),
  );

  Future<void> deleteListing(String id) =>
      _writeListing((transaction) => transaction.delete(_listings.doc(id)));

  Stream<List<Conversation>> watchConversations(String viewerId) =>
      _serverSnapshots(
        _conversations.where('participantIds', arrayContains: viewerId),
      ).map(
        (snapshot) =>
            snapshot.docs
                .map((doc) => Conversation.fromMap(doc.id, doc.data()))
                .toList()
              ..sort(
                (first, second) => second.updatedAt.compareTo(first.updatedAt),
              ),
      );

  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      _serverSnapshots(
        _conversations
            .doc(conversationId)
            .collection('messages')
            .orderBy('sentAt'),
      ).map(
        (snapshot) => snapshot.docs
            .map((doc) => ChatMessage.fromMap(doc.id, doc.data()))
            .toList(),
      );

  Future<Conversation> openConversation(
    Listing listing, {
    required String buyerId,
    required String buyerName,
  }) {
    final reference = _conversations.doc('$buyerId~${listing.id}');
    return _firestore
        .runTransaction<Conversation>((transaction) async {
          final current = await transaction.get(reference);
          final data = current.data();
          if (data != null) return Conversation.fromMap(current.id, data);

          final conversation = Conversation(
            id: reference.id,
            listingId: listing.id,
            listingTitle: listing.title,
            listingPhoto: listing.photos.firstOrNull ?? '',
            sellerId: listing.sellerId,
            sellerName: listing.seller,
            buyerId: buyerId,
            buyerName: buyerName,
            lastMessage: '',
            updatedAt: DateTime.now(),
          );
          transaction.set(reference, {
            ...conversation.toMap(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return conversation;
        }, timeout: _writeTimeout)
        .timeout(_writeTimeout);
  }

  Future<void> sendMessage(
    Conversation conversation, {
    required String senderId,
    required String text,
  }) async {
    final reference = _conversations.doc(conversation.id);
    final key = (senderId, conversation.id);
    final pending = _pendingMessages[key];
    final messages = reference.collection('messages');
    final draft = pending != null && pending.text == text
        ? pending
        : ChatMessage(
            id: messages.doc().id,
            senderId: senderId,
            text: text,
            sentAt: DateTime.now(),
          );
    _pendingMessages[key] = draft;
    final message = messages.doc(draft.id);

    // A lost acknowledgement does not mean the write failed. Retry with the
    // same ID and leave the latest inbox preview alone if it already arrived.
    await _firestore
        .runTransaction<void>((transaction) async {
          final saved = (await transaction.get(message)).data();
          if (saved != null) {
            if (saved['senderId'] != senderId || saved['text'] != text) {
              throw StateError('Unexpected message at this ID.');
            }
            return;
          }
          transaction.set(message, {
            ...draft.toMap(),
            'sentAt': FieldValue.serverTimestamp(),
          });
          transaction.update(reference, {
            'lastMessage': text,
            'lastMessageId': draft.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }, timeout: _writeTimeout)
        .timeout(_writeTimeout);
    if (_pendingMessages[key] == draft) _pendingMessages.remove(key);
  }

  Future<String> uploadPhoto({
    required String sellerId,
    required Uint8List bytes,
    required String filename,
  }) async {
    final storage = _storage;
    if (storage == null) {
      throw StateError('Photo uploads are unavailable in this project.');
    }
    const imageTypes = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'heic': 'image/heic',
    };
    final extension = filename.split('.').last.toLowerCase();
    final contentType = imageTypes[extension];
    if (contentType == null ||
        bytes.isEmpty ||
        bytes.length > 10 * 1024 * 1024) {
      throw const FormatException(
        'Choose a JPEG, PNG, WebP, GIF or HEIC image up to 10 MB.',
      );
    }
    final reference = storage.ref(
      'listing-photos/$sellerId/${newListingId()}.$extension',
    );
    await reference.putData(bytes, SettableMetadata(contentType: contentType));
    return reference.getDownloadURL();
  }
}
