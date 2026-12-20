import 'support/market_fakes.dart';

import 'dart:async';

import 'package:campus_market/main.dart';
import 'package:campus_market/models/chat.dart';
import 'package:campus_market/models/listing.dart';
import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/screens/messages_screen.dart';
import 'package:campus_market/services/auth_service.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:campus_market/state/market_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const _user = MarketUser(
  id: 'widget-test-user',
  name: 'Widget Test',
  email: 'widget-test@sabanciuniv.edu',
  emailVerified: true,
);

class _TestAuth extends Fake implements AuthService {
  final events = StreamController<MarketUser?>();
  @override
  Stream<MarketUser?> get userChanges => events.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    events.add(_user);
  }

  @override
  Future<void> signOut() async => events.add(null);
}

class _TestMarket extends Fake implements MarketService {
  _TestMarket({required this.canUploadPhotos});

  final changes = StreamController<List<Listing>>.broadcast();
  Listing? created;

  @override
  Stream<List<Conversation>> watchConversations(String viewerId) =>
      Stream.value(const <Conversation>[]);

  @override
  final bool canUploadPhotos;

  @override
  String newListingId() => 'new-listing';

  @override
  Future<void> createListing(Listing draft) async {
    created = draft;
  }

  @override
  Stream<List<Listing>> watchListings(String viewerId) => changes.stream;

  @override
  Future<void> saveProfile(MarketUser user) async {}
}

Future<(_TestAuth, _TestMarket)> _start(
  WidgetTester tester, {
  Size size = const Size(430, 932),
  bool canUploadPhotos = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final auth = _TestAuth();
  final service = _TestMarket(canUploadPhotos: canUploadPhotos);
  addTearDown(auth.events.close);
  addTearDown(service.changes.close);
  await tester.pumpWidget(
    CampusMarketApp(
      auth: auth,
      service: service,
      categoryPreferences: MemoryCategoryPreferences(),
    ),
  );
  auth.events.add(null);
  await tester.pumpAndSettle();
  return (auth, service);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Listing _listing({bool sold = false}) => Listing(
  id: 'listing-id',
  title: 'Campus test book',
  price: 175,
  description: 'Bring it to the library.',
  category: 'Textbooks',
  condition: 'Good',
  seller: _user.name,
  sellerId: _user.id,
  isMine: true,
  isSold: sold,
  photos: const [],
);

class _RetryMarket extends _TestMarket {
  _RetryMarket() : super(canUploadPhotos: false);

  final attempts = <String>[];

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      Stream.value(const <ChatMessage>[]);

  @override
  Future<void> sendMessage(
    Conversation conversation, {
    required String senderId,
    required String text,
  }) async {
    attempts.add(text);
    if (attempts.length == 1) throw StateError('Write rejected');
  }
}

void main() {
  testWidgets('failed send preserves the draft until retry succeeds', (
    tester,
  ) async {
    final service = _RetryMarket();
    addTearDown(service.changes.close);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => MarketState(
          service,
          _user,
          categoryPreferences: MemoryCategoryPreferences(),
        ),
        child: MaterialApp(
          home: ConversationScreen(
            conversation: Conversation.fromMap('thread', {
              'buyerId': _user.id,
              'sellerName': 'Seller',
              'listingTitle': 'Campus test book',
            }),
            onOpenListing: (_, _) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final send = find.text('Send');
    const draft = 'Can we meet at the library?';
    await tester.enterText(field, draft);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('Could not send. Try again.'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, draft);
    expect(service.attempts, [draft]);

    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(service.attempts, [draft, draft]);
    expect(find.text('Could not send. Try again.'), findsNothing);
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
  });

  for (final size in [const Size(320, 568), const Size(430, 932)]) {
    testWidgets('login validates and logout clears the session at $size', (
      tester,
    ) async {
      final (_, service) = await _start(tester, size: size);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'demo@example.com');
      await _tap(tester, find.text('Log in'));
      expect(
        find.text('Use a @sabanciuniv.edu email address.'),
        findsOneWidget,
      );
      expect(find.text('Enter a password.'), findsOneWidget);

      await tester.enterText(fields.first, _user.email);
      await tester.enterText(fields.last, 'widget-test-password');
      await _tap(tester, find.text('Log in'));
      await tester.pump();
      service.changes.add([]);
      await tester.pumpAndSettle();
      expect(find.text('Search listings & filters'), findsOneWidget);
      await _tap(tester, find.byTooltip('Log out'));
      await tester.pumpAndSettle();
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Search listings & filters'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a sold listing leaves the open search results', (tester) async {
    final (auth, service) = await _start(tester);
    auth.events.add(_user);
    await tester.pump();
    await tester.pump();
    service.changes.add([_listing()]);
    await tester.pumpAndSettle();

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Textbooks'));
    await _tap(tester, find.text('Search listings & filters'));
    await tester.pumpAndSettle();
    expect(find.text('Campus test book'), findsOneWidget);
    service.changes.add([_listing(sold: true)]);
    await tester.pumpAndSettle();
    expect(find.text('Campus test book'), findsNothing);
    expect(find.text('No listings match your filters.'), findsOneWidget);
  });

  testWidgets('listing form retains inline validation', (tester) async {
    final (auth, service) = await _start(tester);
    auth.events.add(_user);
    await tester.pump();
    await tester.pump();
    service.changes.add([]);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('+ Sell'));
    await tester.pumpAndSettle();
    final price = find.widgetWithText(TextFormField, 'Price (TRY) *');
    await tester.ensureVisible(price);
    await tester.enterText(price, '-20');
    await _tap(tester, find.text('Publish listing'));
    expect(find.text('Add at least one photo.'), findsOneWidget);
    expect(find.text('Enter a title.'), findsOneWidget);
    expect(find.text('Enter a price greater than 0.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('listing form publishes without a photo on Spark', (
    tester,
  ) async {
    final (auth, service) = await _start(tester, canUploadPhotos: false);
    auth.events.add(_user);
    await tester.pump();
    await tester.pump();
    service.changes.add([]);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('+ Sell'));
    await tester.pumpAndSettle();

    expect(find.text('Add photo'), findsNothing);
    for (final entry in {
      'Title *': 'Campus test book',
      'Price (TRY) *': '125',
      'Description *': 'Meet at the campus library.',
    }.entries) {
      final field = find.widgetWithText(TextFormField, entry.key);
      await tester.ensureVisible(field);
      await tester.enterText(field, entry.value);
    }
    await _tap(tester, find.text('Category *'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Textbooks').last);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Condition *'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Good').last);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Publish listing'));
    await tester.pumpAndSettle();
    await _tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.created, isNull);
    await _tap(tester, find.text('Publish listing'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Publish'));
    await tester.pumpAndSettle();

    expect(service.created?.title, 'Campus test book');
    expect(service.created?.photos, isEmpty);
    expect(find.text('Add at least one photo.'), findsNothing);
  });
}
