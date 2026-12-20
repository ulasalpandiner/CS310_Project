import 'dart:async';

import 'package:campus_market/models/chat.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/market_fakes.dart';

typedef _Data = Map<String, dynamic>;

// Retain writes but delay the response, as if the acknowledgement were lost.
class _Firestore extends Fake implements FirebaseFirestore {
  final threads = _Collection();
  final writes = _Writes();
  Completer<void>? acknowledgement;

  @override
  CollectionReference<_Data> collection(String path) {
    expect(path, 'conversations');
    return threads;
  }

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final result = await transactionHandler(writes);
    await acknowledgement?.future;
    return result;
  }
}

// ignore: subtype_of_sealed_class
class _Collection extends Fake implements CollectionReference<_Data> {
  final generated = <String>[];

  @override
  DocumentReference<_Data> doc([String? path]) {
    if (path == null) {
      path = 'message-${generated.length}';
      generated.add(path);
    }
    return _Document(path, this);
  }
}

// ignore: subtype_of_sealed_class
class _Document extends Fake implements DocumentReference<_Data> {
  _Document(this.id, this.messages);
  @override
  final String id;
  final _Collection messages;

  @override
  CollectionReference<_Data> collection(String collectionPath) {
    expect(collectionPath, 'messages');
    return messages;
  }
}

// ignore: subtype_of_sealed_class
class _Snapshot<T> extends Fake implements DocumentSnapshot<T> {
  _Snapshot(this.value);
  final T? value;
  @override
  T? data() => value;
}

class _Writes extends Fake implements Transaction {
  final documents = <String, _Data>{};
  final previews = <String>[];

  @override
  Future<DocumentSnapshot<T>> get<T>(DocumentReference<T> reference) async =>
      _Snapshot<T>(documents[reference.id] as T?);

  @override
  Transaction set<T>(
    DocumentReference<T> reference,
    T data, [
    SetOptions? options,
  ]) {
    expectSync(documents.containsKey(reference.id), isFalse);
    documents[reference.id] = data as _Data;
    return this;
  }

  @override
  Transaction update(DocumentReference reference, Map<Object, Object?> data) {
    final id = data['lastMessageId'] as String;
    expectSync(documents[id]?['text'], data['lastMessage']);
    previews.add(id);
    return this;
  }
}

void main() {
  testWidgets(
    'retry confirms an existing message without another preview write',
    (tester) async {
      final store = _Firestore();
      final market = MarketService(store, null);
      final thread = Conversation.fromMap('thread', {});
      Future<void> send() =>
          market.sendMessage(thread, senderId: 'buyer', text: 'Hello');

      final delayed = store.acknowledgement = Completer<void>();
      final failure = expectLater(send(), throwsA(isA<TimeoutException>()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      await failure;
      expect(store.writes.documents.length, 1);
      expect(store.writes.previews, ['message-0']);
      store.acknowledgement = null;
      await send();
      delayed.complete();
      await tester.pump();
      expect(store.threads.generated, ['message-0']);
      expect(store.writes.previews, ['message-0']);

      // Once delivery is confirmed the same text can be sent intentionally.
      await send();
      expect(store.writes.previews, ['message-0', 'message-1']);
    },
  );

  testWidgets('opening a conversation does not wait indefinitely', (
    tester,
  ) async {
    final store = _Firestore()..acknowledgement = Completer<void>();
    final market = MarketService(store, null);
    final opening = market.openConversation(
      testBook(),
      buyerId: 'buyer',
      buyerName: 'Buyer',
    );
    final failure = expectLater(opening, throwsA(isA<TimeoutException>()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    await failure;
    store.acknowledgement!.complete();
    await tester.pump();
    expect(store.writes.documents.keys, ['buyer~book']);
  });
}
