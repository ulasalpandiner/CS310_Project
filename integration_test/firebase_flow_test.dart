import 'dart:convert';
import 'dart:io';

import 'package:campus_market/models/listing.dart';
import 'package:campus_market/services/auth_service.dart';
import 'package:campus_market/services/firebase_setup.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _demoProject = 'demo-campusmarket-step3';
const _timeout = Duration(seconds: 12);

Future<void> _openEmulatorVerificationLink(String email) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.http(
        '$firebaseEmulatorHost:9099',
        '/emulator/v1/projects/$_demoProject/oobCodes',
      ),
    );
    final response = await request.close();
    final payload =
        jsonDecode(await response.transform(utf8.decoder).join())
            as Map<String, dynamic>;
    final codes = (payload['oobCodes'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final record = codes.lastWhere((code) => code['email'] == email);
    final link = Uri.parse(
      record['oobLink'] as String,
    ).replace(host: firebaseEmulatorHost);
    final confirmation = await (await client.getUrl(link)).close();
    expect(confirmation.statusCode, 200);
    await confirmation.drain<void>();
  } finally {
    client.close();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android uses Firebase Auth, Storage and Firestore with rules', (
    _,
  ) async {
    const cloudProject = String.fromEnvironment('FIREBASE_PROJECT_ID');
    expect(
      cloudProject,
      isEmpty,
      reason: 'This check requires the local emulator.',
    );
    await initializeCampusFirebase();
    final auth = AuthService();
    final market = MarketService(
      FirebaseFirestore.instance,
      FirebaseStorage.instance,
    );
    await auth.signOut();

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final password = 'local-test-$stamp';
    final sellerEmail = 'seller-$stamp@sabanciuniv.edu';
    final buyerEmail = 'buyer-$stamp@sabanciuniv.edu';
    final observerEmail = 'observer-$stamp@sabanciuniv.edu';
    final authSdk = FirebaseAuth.instance;

    Future<void> register(String email, String name) async {
      await auth.signUp(name: name, email: email, password: password);
      expect(authSdk.currentUser?.emailVerified, isFalse);
      expect(await auth.checkVerification(), isFalse);
      await _openEmulatorVerificationLink(email);
      expect(await auth.checkVerification(), isTrue);
    }

    await register(sellerEmail, 'Demo Seller');
    final seller = await auth.userChanges.first.timeout(_timeout);
    expect(seller?.isCampusMember, isTrue);
    await market.saveProfile(seller!).timeout(_timeout);
    final profile = await market.getProfile(seller.id).timeout(_timeout);
    expect(profile?.name, 'Demo Seller');
    expect(profile?.id, seller.id);
    expect(profile?.email, sellerEmail);
    expect(profile?.emailVerified, isTrue);

    final photo = await rootBundle.load('assets/images/textbook-photo.jpg');
    final photoUrl = await market
        .uploadPhoto(
          sellerId: seller.id,
          bytes: photo.buffer.asUint8List(),
          filename: 'textbook.jpg',
        )
        .timeout(_timeout);
    expect(resolveListingPhoto(photoUrl), isNotEmpty);
    final listingId = market.newListingId();
    final textOnlyListingId = market.newListingId();
    final textOnlyMarket = MarketService(FirebaseFirestore.instance, null);
    expect(textOnlyMarket.canUploadPhotos, isFalse);
    Listing item(
      String title, {
      required String id,
      required List<String> photos,
      double price = 125,
    }) => Listing(
      id: id,
      title: title,
      price: price,
      description: 'Meet at the campus library.',
      category: 'Textbooks',
      condition: 'Good',
      seller: seller.name,
      sellerId: seller.id,
      isMine: true,
      photos: photos,
    );
    Future<Listing> listingFor(String uid, String id) => market
        .watchListings(uid)
        .expand((items) => items)
        .firstWhere((item) => item.id == id)
        .timeout(_timeout);

    await market
        .createListing(item('Demo book', id: listingId, photos: [photoUrl]))
        .timeout(_timeout);
    final original = await listingFor(seller.id, listingId);
    expect(original.isMine, isTrue);
    expect(original.price, 125);
    expect(original.photos, [photoUrl]);
    await market
        .updateListing(
          item(
            'Demo book revised',
            id: listingId,
            photos: [photoUrl],
            price: 99.50,
          ),
        )
        .timeout(_timeout);
    final edited = await listingFor(seller.id, listingId);
    expect(edited.title, 'Demo book revised');
    expect(edited.price, 99.50);
    expect(edited.postedAt, original.postedAt);
    expect(edited.sellerId, seller.id);
    expect(edited.photos, original.photos);
    await textOnlyMarket
        .createListing(item('Demo notebook', id: textOnlyListingId, photos: []))
        .timeout(_timeout);
    await auth.signOut();
    expect(authSdk.currentUser, isNull);

    await register(buyerEmail, 'Demo Buyer');
    final buyerId = authSdk.currentUser!.uid;
    final denied = isA<FirebaseException>().having(
      (error) => error.code,
      'code',
      'permission-denied',
    );
    await expectLater(
      market.getProfile(seller.id).timeout(_timeout),
      throwsA(denied),
    );
    await expectLater(
      market.markSold(listingId).timeout(_timeout),
      throwsA(denied),
    );
    final buyerView = await listingFor(buyerId, listingId);
    expect(buyerView.isMine, isFalse);
    expect(buyerView.price, edited.price);
    expect(resolveListingPhoto(buyerView.photos.single), isNotEmpty);
    await expectLater(
      market
          .updateListing(
            item('Unauthorized edit', id: listingId, photos: [photoUrl]),
          )
          .timeout(_timeout),
      throwsA(denied),
    );
    await expectLater(
      market.deleteListing(listingId).timeout(_timeout),
      throwsA(denied),
    );
    final chat = await market
        .openConversation(buyerView, buyerId: buyerId, buyerName: 'Demo Buyer')
        .timeout(_timeout);
    await market
        .sendMessage(chat, senderId: buyerId, text: 'Still available?')
        .timeout(_timeout);
    expect(
      (await market
              .watchMessages(chat.id)
              .firstWhere((messages) => messages.isNotEmpty)
              .timeout(_timeout))
          .single
          .text,
      'Still available?',
    );
    final textOnlyView = await listingFor(buyerId, textOnlyListingId);
    expect(textOnlyView.photos, isEmpty);
    final textOnlyChat = await textOnlyMarket
        .openConversation(
          textOnlyView,
          buyerId: buyerId,
          buyerName: 'Demo Buyer',
        )
        .timeout(_timeout);
    expect(textOnlyChat.listingPhoto, isEmpty);
    await auth.signOut();

    await register(observerEmail, 'Demo Observer');
    final observerId = authSdk.currentUser!.uid;
    expect(
      await market.watchConversations(observerId).first.timeout(_timeout),
      isEmpty,
    );
    await expectLater(
      market.watchMessages(chat.id).first.timeout(_timeout),
      throwsA(
        isA<FirebaseException>().having(
          (error) => error.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    await auth.signOut();

    await expectLater(
      auth
          .signIn(email: sellerEmail, password: 'wrong-$stamp')
          .timeout(_timeout),
      throwsA(
        isA<FirebaseAuthException>().having(
          AuthService.errorMessage,
          'message',
          'The email or password is incorrect.',
        ),
      ),
    );
    expect(authSdk.currentUser, isNull);
    await auth.signIn(email: sellerEmail, password: password).timeout(_timeout);
    expect(authSdk.currentUser?.uid, seller.id);
    final inbox = await market
        .watchConversations(seller.id)
        .firstWhere((threads) => threads.any((thread) => thread.id == chat.id))
        .timeout(_timeout);
    expect(
      inbox.firstWhere((thread) => thread.id == chat.id).lastMessage,
      'Still available?',
    );
    await market
        .sendMessage(chat, senderId: seller.id, text: 'Yes')
        .timeout(_timeout);
    final replies = await market
        .watchMessages(chat.id)
        .firstWhere((rows) => rows.length == 2)
        .timeout(_timeout);
    expect(replies.last.text, 'Yes');
    expect(replies.last.senderId, seller.id);
    await auth.signOut();
    await auth.signIn(email: buyerEmail, password: password).timeout(_timeout);
    final reopened = await market
        .openConversation(buyerView, buyerId: buyerId, buyerName: 'Demo Buyer')
        .timeout(_timeout);
    expect(reopened.id, chat.id);
    expect(reopened.lastMessage, 'Yes');
    expect(
      (await market.watchMessages(chat.id).first.timeout(_timeout))
          .map((m) => m.text)
          .toList(),
      ['Still available?', 'Yes'],
    );
    await auth.signOut();
    await auth.signIn(email: sellerEmail, password: password).timeout(_timeout);
    final restored = await listingFor(seller.id, listingId);
    expect(restored.title, edited.title);
    expect(restored.price, edited.price);
    expect(restored.isSold, isFalse);
    await market.markSold(listingId).timeout(_timeout);
    expect((await listingFor(seller.id, listingId)).isSold, isTrue);
    await market.deleteListing(listingId).timeout(_timeout);
    await textOnlyMarket.deleteListing(textOnlyListingId).timeout(_timeout);
    final remaining = await market
        .watchListings(seller.id)
        .first
        .timeout(_timeout);
    final ids = remaining.map((item) => item.id);
    expect(ids, isNot(contains(listingId)));
    expect(ids, isNot(contains(textOnlyListingId)));
    await auth.signOut();
  });
}
