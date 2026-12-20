import 'dart:async';

import 'package:campus_market/models/chat.dart';
import 'package:campus_market/screens/messages_screen.dart';
import 'package:campus_market/state/market_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/market_fakes.dart';

class _Chat extends StreamMarketService {
  int watchesInbox = 0;
  int watchesThread = 0;
  final firstSend = Completer<void>();
  final sent = <String>[];

  @override
  Stream<List<Conversation>> watchConversations(String viewerId) {
    if (++watchesInbox == 1) return Stream.error(TimeoutException('inbox'));
    return Stream.value([]);
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    if (++watchesThread == 1) return Stream.error(TimeoutException('thread'));
    return Stream.value([]);
  }

  @override
  Future<void> sendMessage(
    Conversation conversation, {
    required String senderId,
    required String text,
  }) async {
    sent.add(text);
    if (sent.length == 1) await firstSend.future;
  }
}

Future<_Chat> _display(WidgetTester tester, Widget screen) async {
  final service = _Chat();
  addTearDown(service.changes.close);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => MarketState(
        service,
        testUser,
        categoryPreferences: MemoryCategoryPreferences(),
      ),
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

void main() {
  testWidgets('inbox retry moves from an error to an empty server result', (
    tester,
  ) async {
    final service = await _display(
      tester,
      MessagesScreen(onOpenListing: (_, _) async {}),
    );
    expect(find.text('Could not load conversations.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(service.watchesInbox, 2);
    expect(find.text('No conversations yet.'), findsOneWidget);
  });

  testWidgets('retry a thread and keep the draft after a delayed send', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final service = await _display(
      tester,
      ConversationScreen(
        conversation: Conversation.fromMap('thread', {'buyerId': testUser.id}),
        onOpenListing: (_, _) async {},
      ),
    );
    expect(find.text('Could not load messages.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(service.watchesThread, 2);
    expect(
      find.text('Start a conversation about this listing.'),
      findsOneWidget,
    );
    final input = find.byType(TextField);
    final send = find.widgetWithText(ElevatedButton, 'Send');
    await tester.enterText(input, 'Hello');
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    await tester.tap(send);
    await tester.pump();
    expect(tester.widget<ElevatedButton>(send).onPressed, isNull);
    service.firstSend.completeError(TimeoutException('unconfirmed'));
    await tester.pumpAndSettle();
    expect(
      find.text('Send not confirmed. Retry this message.'),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(input).controller!.text, 'Hello');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(service.sent, ['Hello', 'Hello']);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
  });
}
