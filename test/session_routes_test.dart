import 'support/market_fakes.dart';

import 'dart:async';

import 'package:campus_market/main.dart';
import 'package:campus_market/models/chat.dart';
import 'package:campus_market/models/listing.dart';
import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/services/auth_service.dart';
import 'package:campus_market/services/market_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Sessions extends Fake implements AuthService {
  final events = StreamController<MarketUser?>();
  @override
  Stream<MarketUser?> get userChanges => events.stream;
  @override
  Future<void> signOut() async => events.add(null);
  @override
  bool get needsNameRetry => false;
  @override
  String? get verificationDeliveryError => null;
}

class _Market extends Fake implements MarketService {
  final profileIds = <String>[];

  @override
  Future<void> saveProfile(MarketUser user) async => profileIds.add(user.id);

  @override
  Stream<List<Conversation>> watchConversations(String viewerId) =>
      Stream.value(const <Conversation>[]);

  @override
  Stream<List<Listing>> watchListings(String viewerId) => Stream.value([]);
}

MarketUser _account(String uid, {bool verified = true}) => MarketUser(
  id: uid,
  name: 'Test account',
  email: '$uid@sabanciuniv.edu',
  emailVerified: verified,
);

Future<(_Sessions, _Market)> _openApp(WidgetTester tester) async {
  final auth = _Sessions();
  final market = _Market();
  addTearDown(auth.events.close);
  await tester.pumpWidget(
    CampusMarketApp(
      auth: auth,
      service: market,
      categoryPreferences: MemoryCategoryPreferences(),
    ),
  );
  expect(find.byType(CircularProgressIndicator), findsOneWidget);
  return (auth, market);
}

void main() {
  testWidgets('a restored session opens Home and logout clears nested routes', (
    tester,
  ) async {
    final (auth, market) = await _openApp(tester);
    // Firebase's first event on reopening can already contain a signed-in user.
    auth.events.add(_account('seller'));
    await tester.pumpAndSettle();
    expect(market.profileIds, ['seller']);
    expect(find.text('Log in'), findsNothing);
    await tester.tap(find.text('My listings'));
    await tester.pumpAndSettle();
    expect(find.text('Your active and sold items'), findsOneWidget);

    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.text('Log in'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isFalse);
    await tester.pumpAndSettle();
    expect(
      find.text('Your active and sold items', skipOffstage: false),
      findsNothing,
    );
    expect(find.byTooltip('Log out', skipOffstage: false), findsNothing);
    expect(find.text('Log in'), findsOneWidget);

    auth.events.add(_account('buyer'));
    await tester.pumpAndSettle();
    expect(market.profileIds, ['seller', 'buyer']);
  });

  testWidgets('a pending account cannot open Home or write a profile', (
    tester,
  ) async {
    final (auth, market) = await _openApp(tester);
    auth.events.add(_account('seller', verified: false));
    await tester.pumpAndSettle();
    expect(find.text('I have verified my email'), findsOneWidget);
    expect(find.text('My listings'), findsNothing);
    expect(market.profileIds, isEmpty);
    auth.events.add(_account('seller'));
    await tester.pumpAndSettle();
    expect(find.text('My listings'), findsOneWidget);
    expect(market.profileIds, ['seller']);
  });
}
