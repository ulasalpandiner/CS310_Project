import 'support/market_fakes.dart';

import 'dart:async';

import 'package:campus_market/models/chat.dart';
import 'package:campus_market/models/listing.dart';
import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/screens/home_screen.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:campus_market/state/market_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const _seller = MarketUser(
  id: 'seller-id',
  name: 'Test Seller',
  email: 'seller@sabanciuniv.edu',
  emailVerified: true,
);

class _ListingService extends Fake implements MarketService {
  final changes = StreamController<List<Listing>>.broadcast();
  final drafts = <Listing>[];
  Completer<void>? pending;
  Listing? saved;
  int ids = 0;

  @override
  bool get canUploadPhotos => false;

  @override
  Stream<List<Conversation>> watchConversations(String viewerId) =>
      Stream.value(const <Conversation>[]);

  @override
  Stream<List<Listing>> watchListings(String viewerId) => changes.stream;

  @override
  Future<void> saveProfile(MarketUser user) async {}

  @override
  String newListingId() => 'item-${++ids}';

  @override
  Future<void> createListing(Listing draft) async {
    drafts.add(draft);
    await pending?.future;
    saved = draft;
    changes.add([draft]);
  }

  @override
  Future<void> updateListing(Listing listing) async {
    expect(listing.id, saved!.id);
    saved = listing;
    changes.add([listing]);
  }

  @override
  Future<void> markSold(String id) async {
    expect(id, saved!.id);
    await pending?.future;
    saved = Listing.fromMap(id, {
      ...saved!.toMap(),
      'isSold': true,
    }, _seller.id);
    changes.add([saved!]);
  }

  @override
  Future<void> deleteListing(String id) async {
    expect(id, saved!.id);
    saved = null;
    changes.add([]);
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
}

Future<_ListingService> _newDraft(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final service = _ListingService();
  addTearDown(service.changes.close);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => MarketState(
        service,
        _seller,
        categoryPreferences: MemoryCategoryPreferences(),
      ),
      child: MaterialApp(home: HomeScreen(onLogout: () async {})),
    ),
  );
  service.changes.add([]);
  await tester.pumpAndSettle();
  await _tap(tester, '+ Sell');
  await _enter(tester, 'Title *', 'Physics book');
  await _enter(tester, 'Description *', 'Pick up at the library.');
  await _tap(tester, 'Category *');
  await _tap(tester, 'Textbooks');
  await _tap(tester, 'Condition *');
  await _tap(tester, 'Good');
  return service;
}

void main() {
  test('missing and sub-kuruş prices do not look like free listings', () {
    for (final price in [null, 0.001, 'invalid']) {
      final listing = Listing.fromMap('id', {'price': price}, _seller.id);
      expect(listing.priceLabel, 'Price unavailable');
      expect(listing.isMine, isFalse);
      expect(listing.photos, isEmpty);
    }
  });

  testWidgets(
    'TRY prices require at most two decimals and accept comma or dot',
    (tester) async {
      final service = await _newDraft(tester);
      for (final value in ['0,001', '12.345', '1e2']) {
        await _enter(tester, 'Price (TRY) *', value);
        await _tap(tester, 'Publish listing');
        expect(
          find.textContaining('Use up to two decimal places'),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
        expect(service.drafts, isEmpty);
      }
      await _enter(tester, 'Price (TRY) *', '0.01');
      await _tap(tester, 'Publish listing');
      await _tap(tester, 'Cancel');
      expect(service.drafts, isEmpty);
      await _enter(tester, 'Price (TRY) *', '120,50');
      await _tap(tester, 'Publish listing');
      await _tap(tester, 'Publish');
      expect(service.drafts.single.price, 120.50);
      expect(service.saved!.priceLabel, 'TRY 120.50');
      expect(service.saved!.sellerId, _seller.id);
    },
  );

  testWidgets(
    'pending publish locks inputs, failures preserve one editable draft',
    (tester) async {
      final service = await _newDraft(tester);
      await _enter(tester, 'Price (TRY) *', '25.75');
      final publish = find.widgetWithText(ElevatedButton, 'Publish listing');
      for (final error in [StateError('failed'), TimeoutException('slow')]) {
        final pending = service.pending = Completer<void>();
        await _tap(tester, 'Publish listing');
        await tester.tap(find.text('Publish'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(tester.widget<ElevatedButton>(publish).onPressed, isNull);
        for (final field in tester.widgetList<TextFormField>(
          find.byType(TextFormField),
        )) {
          expect(field.enabled, isFalse);
        }
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.text('Create listing'), findsOneWidget);
        pending.completeError(error);
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            error is TimeoutException
                ? 'Check My listings'
                : 'Your changes are still here',
          ),
          findsOneWidget,
        );
        expect(find.text('Physics book'), findsOneWidget);
        expect(find.text('25.75'), findsOneWidget);
        expect(tester.widget<ElevatedButton>(publish).onPressed, isNotNull);
        expect(service.saved, isNull);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
      service.pending = null;
      await _tap(tester, 'Publish listing');
      await _tap(tester, 'Publish');
      expect(service.drafts.map((draft) => draft.id), [
        'item-1',
        'item-1',
        'item-1',
      ]);
      expect(service.saved!.price, 25.75);
    },
  );

  testWidgets('owner can edit, mark sold and delete through My listings', (
    tester,
  ) async {
    final service = await _newDraft(tester);
    await _enter(tester, 'Price (TRY) *', '100');
    await _tap(tester, 'Publish listing');
    await _tap(tester, 'Publish');
    final original = service.saved!;
    await _tap(tester, 'My listings');
    expect(find.text('TRY 100'), findsOneWidget);
    await _tap(tester, 'Edit');
    await _enter(tester, 'Price (TRY) *', '99.95');
    await _tap(tester, 'Save changes');
    await _tap(tester, 'Save');
    expect(find.text('TRY 99.95'), findsOneWidget);
    expect(service.saved!.sellerId, original.sellerId);
    expect(service.saved!.postedAt, original.postedAt);
    final pending = service.pending = Completer<void>();
    await _tap(tester, 'Mark as sold');
    await _tap(tester, 'Mark sold');
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Delete'))
          .onPressed,
      isNull,
    );
    pending.completeError(TimeoutException('slow'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check My listings'), findsOneWidget);
    expect(service.saved!.isSold, isFalse);
    service.pending = null;
    await _tap(tester, 'Mark as sold');
    await _tap(tester, 'Mark sold');
    expect(find.text('SOLD'), findsOneWidget);
    expect(find.text('Mark as sold'), findsNothing);
    await _tap(tester, 'Delete');
    await _tap(tester, 'Cancel');
    expect(service.saved, isNotNull);
    await _tap(tester, 'Delete');
    await _tap(tester, 'Delete');
    expect(find.text('You have no listings yet.'), findsOneWidget);
    expect(service.saved, isNull);
  });
}
