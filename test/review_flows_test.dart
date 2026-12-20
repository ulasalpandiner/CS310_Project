import 'dart:async';

import 'package:campus_market/models/chat.dart';
import 'package:campus_market/models/listing.dart';
import 'package:campus_market/screens/home_screen.dart';
import 'package:campus_market/screens/messages_screen.dart';
import 'package:campus_market/state/market_state.dart';
import 'package:campus_market/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/market_fakes.dart';

final _book = Listing.fromMap('item', {
  ...testBook().toMap(),
  'sellerId': 'other',
  'seller': 'Seller',
}, testUser.id);

final _thread = Conversation.fromMap('thread', {
  'listingId': _book.id,
  'listingTitle': _book.title,
  'sellerId': _book.sellerId,
  'sellerName': _book.seller,
  'buyerId': testUser.id,
  'buyerName': testUser.name,
});

class _BuyerService extends StreamMarketService {
  int opens = 0;
  Completer<void>? pendingOpen;

  @override
  Stream<List<Conversation>> watchConversations(String viewerId) =>
      Stream.value([_thread]);

  @override
  Future<Conversation> openConversation(
    Listing listing, {
    required String buyerId,
    required String buyerName,
  }) async {
    opens++;
    await pendingOpen?.future;
    return _thread;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      Stream.value([]);
}

Future<_BuyerService> _start(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(480, 1000);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final service = _BuyerService();
  addTearDown(service.changes.close);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => MarketState(
        service,
        testUser,
        categoryPreferences: MemoryCategoryPreferences(),
      ),
      child: MaterialApp(
        theme: campusMarketTheme(),
        home: HomeScreen(onLogout: () async {}),
      ),
    ),
  );
  service.changes.add([_book]);
  await tester.pumpAndSettle();
  return service;
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Message seller returns to the existing thread and its draft', (
    tester,
  ) async {
    final service = await _start(tester);
    await _tap(tester, 'Calculus book');
    await _tap(tester, 'Message seller');
    expect(
      find.byType(ConversationScreen),
      findsOneWidget,
      reason: 'First tap should open conversation',
    );
    await tester.enterText(find.byType(TextField), 'Still available?');
    for (var round = 0; round < 2; round++) {
      await _tap(tester, 'Calculus book');
      expect(find.text('Listing details'), findsOneWidget);
      await _tap(tester, 'Message seller');
      expect(
        find.byType(ConversationScreen),
        findsOneWidget,
        reason: 'One tap should return to the conversation',
      );
      expect(
        find.byType(ConversationScreen, skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('Still available?'), findsOneWidget);
      expect(service.opens, 1);
    }
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Listing details'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Search listings & filters'), findsOneWidget);
  });

  testWidgets('a thread opened from Messages is reused from its listing', (
    tester,
  ) async {
    final service = await _start(tester);
    await _tap(tester, 'Messages');
    await _tap(tester, 'Seller');
    await _tap(tester, 'Calculus book');
    await _tap(tester, 'Message seller');
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(service.opens, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(MessagesScreen), findsOneWidget);
  });

  testWidgets('two taps during one request open only one thread', (
    tester,
  ) async {
    final service = await _start(tester);
    final pending = service.pendingOpen = Completer<void>();
    await _tap(tester, 'Calculus book');
    await tester.tap(find.text('Message seller'));
    await tester.tap(find.text('Message seller'));
    expect(service.opens, 1);
    pending.complete();
    await tester.pumpAndSettle();
    expect(
      find.byType(ConversationScreen, skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('closing Filters discards unapplied category and price edits', (
    tester,
  ) async {
    await _start(tester);
    await _tap(tester, 'Search listings & filters');
    await _tap(tester, 'Filters');
    await _tap(tester, 'All items');
    await _tap(tester, 'Electronics');
    final min = find.widgetWithText(TextFormField, 'Min price (TRY)');
    final max = find.widgetWithText(TextFormField, 'Max price (TRY)');
    await tester.enterText(min, '500');
    await _tap(tester, 'Filters');
    expect(find.text('Calculus book'), findsOneWidget);
    await _tap(tester, 'Filters');
    expect(find.text('All items'), findsOneWidget);
    await _tap(tester, 'Apply filters');
    expect(
      find.text('Calculus book'),
      findsOneWidget,
      reason:
          'Unapplied price unexpectedly carried over after closing the filters',
    );

    await _tap(tester, 'Filters');
    await tester.enterText(min, '75,5');
    await tester.enterText(max, '120');
    await _tap(tester, 'Apply filters');
    await _tap(tester, 'Filters (1)');
    await tester.enterText(min, '2');
    await tester.enterText(max, '10');
    await _tap(tester, 'Filters (1)');
    await _tap(tester, 'Filters (1)');
    expect(tester.widget<TextFormField>(min).controller!.text, '75.5');
    expect(tester.widget<TextFormField>(max).controller!.text, '120');
    await _tap(tester, 'Apply filters');
    expect(find.text('Calculus book'), findsOneWidget);
    expect(find.text('Min TRY 75.5'), findsOneWidget);
    expect(find.text('Max TRY 120'), findsOneWidget);
  });
}
