import 'dart:async';

import 'package:campus_market/models/chat.dart';
import 'package:campus_market/models/listing.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

const _deadline = Duration(seconds: 10);

typedef _Rows = Map<String, dynamic>;

class _TestFirestore extends Fake implements FirebaseFirestore {
  final listings = _TestCollection();
  final conversations = _TestCollection();
  final messages = _TestCollection();

  @override
  CollectionReference<_Rows> collection(String path) {
    if (path == 'conversations') return conversations;
    expect(path, 'listings');
    return listings;
  }

  _TestFirestore() {
    conversations.thread = _TestThread(messages);
  }
}

// ignore: subtype_of_sealed_class
class _TestThread extends Fake implements DocumentReference<_Rows> {
  _TestThread(this.messages);
  final _TestCollection messages;

  @override
  CollectionReference<_Rows> collection(String collectionPath) {
    expect(collectionPath, 'messages');
    return messages;
  }
}

// A test-only query supplies timed snapshots without Firebase or a device.
// ignore: subtype_of_sealed_class
class _TestCollection extends Fake implements CollectionReference<_Rows> {
  final events = StreamController<QuerySnapshot<_Rows>>.broadcast();
  late final _TestThread thread;

  @override
  DocumentReference<_Rows> doc([String? path]) {
    expect(path, 'thread');
    return thread;
  }

  @override
  Query<_Rows> orderBy(Object field, {bool descending = false}) {
    expect(field, 'sentAt');
    expect(descending, isFalse);
    return this;
  }

  @override
  Query<_Rows> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    if (field is String) {
      expect(field, 'participantIds');
      expect(arrayContains, 'viewer');
    }
    return this;
  }

  @override
  Stream<QuerySnapshot<_Rows>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    expect(includeMetadataChanges, isTrue);
    return events.stream;
  }
}

class _TestSnapshot extends Fake implements QuerySnapshot<_Rows> {
  _TestSnapshot({
    bool isFromCache = false,
    bool hasPendingWrites = false,
    this.docs = const [],
  }) : metadata = _TestMetadata(isFromCache, hasPendingWrites);

  @override
  final SnapshotMetadata metadata;

  @override
  final List<QueryDocumentSnapshot<_Rows>> docs;
}

class _TestMetadata extends Fake implements SnapshotMetadata {
  _TestMetadata(this.isFromCache, this.hasPendingWrites);

  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;
}

// The Firestore SDK constructs snapshots internally. This fixture supplies
// the document ID and fields that the production converter consumes.
// ignore: subtype_of_sealed_class
class _TestListing extends Fake implements QueryDocumentSnapshot<_Rows> {
  _TestListing(this.id, this.title);

  @override
  final String id;
  final String title;

  @override
  _Rows data() => {'title': title, 'sellerId': 'viewer'};
}

void main() {
  testWidgets('chat reads time out and recover from server snapshots', (
    tester,
  ) async {
    final firestore = _TestFirestore();
    final market = MarketService(firestore, null);
    final errors = <Object>[];
    final inbox = <List<Conversation>>[];
    final messages = <List<ChatMessage>>[];
    final inboxSub = market
        .watchConversations('viewer')
        .listen(inbox.add, onError: errors.add);
    final messagesSub = market
        .watchMessages('thread')
        .listen(messages.add, onError: errors.add);
    addTearDown(firestore.conversations.events.close);
    addTearDown(firestore.messages.events.close);
    addTearDown(inboxSub.cancel);
    addTearDown(messagesSub.cancel);

    firestore.conversations.events.add(_TestSnapshot(isFromCache: true));
    firestore.messages.events.add(_TestSnapshot(hasPendingWrites: true));
    await tester.pump(_deadline);
    expect(inbox, isEmpty);
    expect(messages, isEmpty);
    expect(errors, [isA<TimeoutException>(), isA<TimeoutException>()]);

    firestore.conversations.events.add(_TestSnapshot());
    firestore.messages.events.add(_TestSnapshot());
    await tester.pump();
    expect(inbox.single, isEmpty);
    expect(messages.single, isEmpty);
  });

  testWidgets('initial server read times out and recovers to live listings', (
    tester,
  ) async {
    final firestore = _TestFirestore();
    final market = MarketService(
      firestore,
      null,
      initialReadTimeout: _deadline,
    );
    final values = <List<Listing>>[];
    final errors = <Object>[];
    final subscription = market
        .watchListings('viewer')
        .listen(values.add, onError: errors.add);
    addTearDown(firestore.listings.events.close);
    addTearDown(subscription.cancel);

    firestore.listings.events.add(
      _TestSnapshot(
        isFromCache: true,
        docs: [_TestListing('private', 'Cached')],
      ),
    );
    firestore.listings.events.add(
      _TestSnapshot(
        hasPendingWrites: true,
        docs: [_TestListing('pending', 'Pending')],
      ),
    );
    await tester.pump(_deadline - const Duration(seconds: 1));
    expect(values, isEmpty);
    expect(errors, isEmpty);

    await tester.pump(const Duration(seconds: 1));
    expect(errors, hasLength(1));
    expect(errors.single, isA<TimeoutException>());

    firestore.listings.events.add(_TestSnapshot());
    await tester.pump();
    expect(values, hasLength(1));
    expect(values.single, isEmpty);

    await tester.pump(_deadline * 2);
    expect(errors, hasLength(1));

    firestore.listings.events.add(
      _TestSnapshot(docs: [_TestListing('first', 'Server listing')]),
    );
    await tester.pump();
    expect(values.last.single.title, 'Server listing');
    expect(values.last.single.isMine, isTrue);
  });

  testWidgets('a Firebase read error arrives without a later timeout', (
    tester,
  ) async {
    final firestore = _TestFirestore();
    final market = MarketService(
      firestore,
      null,
      initialReadTimeout: _deadline,
    );
    final errors = <Object>[];
    final subscription = market
        .watchListings('viewer')
        .listen((_) {}, onError: errors.add);
    addTearDown(firestore.listings.events.close);
    addTearDown(subscription.cancel);

    final denied = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
    );
    firestore.listings.events.addError(denied);
    await tester.pump(_deadline * 2);
    expect(errors, [same(denied)]);
  });

  testWidgets('retry cancels the previous read deadline', (tester) async {
    final firestore = _TestFirestore();
    final market = MarketService(
      firestore,
      null,
      initialReadTimeout: _deadline,
    );
    final errors = <Object>[];
    final watch = market.watchListings('viewer');
    addTearDown(firestore.listings.events.close);

    final first = watch.listen((_) {}, onError: errors.add);
    await tester.pump(const Duration(seconds: 9));
    unawaited(first.cancel());

    final retry = watch.listen((_) {}, onError: errors.add);
    addTearDown(retry.cancel);
    await tester.pump(const Duration(seconds: 1));
    expect(errors, isEmpty);
    await tester.pump(const Duration(seconds: 9));
    expect(errors, [isA<TimeoutException>()]);
  });
}
