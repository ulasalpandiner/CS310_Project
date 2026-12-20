import 'dart:async';

import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/services/category_preferences.dart';
import 'package:campus_market/state/market_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/market_fakes.dart';

Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  test('Firestore stream drives loading, data, error and retry', () async {
    final service = StreamMarketService();
    final state = MarketState(
      service,
      testUser,
      categoryPreferences: MemoryCategoryPreferences(),
    );
    expect(state.feedLoading, isTrue);
    service.changes.add([testBook()]);
    await tick();
    expect(state.search().single.title, 'Calculus book');
    service.changes.addError(StateError('Connection lost'));
    await tick();
    expect(state.listingError, isTrue);
    expect(state.feedReady, isFalse);
    state.refreshFeed();
    expect(state.feedLoading, isTrue);
    expect(service.watches, 2);
    service.changes.add([testBook(title: 'Updated book', price: 200)]);
    await tick();
    expect(state.search().single.price, 200);
    expect(state.listingError, isFalse);
    service.changes.add([testBook(sold: true)]);
    await tick();
    expect(state.search(), isEmpty);
    state.dispose();
    await service.changes.close();
  });

  test(
    'category restores after a new session and is isolated by UID',
    () async {
      final prefs = MemoryCategoryPreferences();
      final service = StreamMarketService();
      final first = MarketState(service, testUser, categoryPreferences: prefs);
      await tick();
      await first.selectCategory('Textbooks');
      first.dispose();
      final reopened = MarketState(
        service,
        testUser,
        categoryPreferences: prefs,
      );
      await tick();
      expect(reopened.category, 'Textbooks');
      expect(reopened.categoryRestoring, isFalse);
      const other = MarketUser(
        id: 'other',
        name: 'Other',
        email: 'other@sabanciuniv.edu',
        emailVerified: true,
      );
      final secondUser = MarketState(
        service,
        other,
        categoryPreferences: prefs,
      );
      await tick();
      expect(secondUser.category, MarketState.allItems);
      expect(
        DeviceCategoryPreferences.keyFor(other.id),
        isNot(DeviceCategoryPreferences.keyFor(testUser.id)),
      );
      reopened.dispose();
      secondUser.dispose();
      await service.changes.close();
    },
  );

  test(
    'invalid saved category falls back and fast taps save in order',
    () async {
      final prefs = MemoryCategoryPreferences()
        ..values[testUser.id] = 'Removed';
      final service = StreamMarketService();
      final state = MarketState(service, testUser, categoryPreferences: prefs);
      await tick();
      expect(state.category, MarketState.allItems);
      final a = state.selectCategory('Textbooks');
      final b = state.selectCategory('Electronics');
      final c = state.selectCategory('Dorm items');
      await Future.wait([a, b, c]);
      expect(prefs.writes, ['Textbooks', 'Electronics', 'Dorm items']);
      expect(prefs.values[testUser.id], 'Dorm items');
      state.dispose();
      await service.changes.close();
    },
  );

  test('late restoration cannot overwrite a newer selection', () async {
    final prefs = MemoryCategoryPreferences()
      ..pendingRead = Completer<String?>();
    final service = StreamMarketService();
    final state = MarketState(service, testUser, categoryPreferences: prefs);
    await state.selectCategory('Clothing');
    prefs.pendingRead!.complete('Textbooks');
    await tick();
    expect(state.category, 'Clothing');
    expect(state.categoryRestoring, isFalse);
    state.dispose();
    await service.changes.close();
  });

  test('a slow retry cannot overwrite a newer category read', () async {
    final prefs = MemoryCategoryPreferences()..failRead = true;
    final service = StreamMarketService();
    final state = MarketState(service, testUser, categoryPreferences: prefs);
    await tick();
    expect(state.categoryError, isNotNull);
    final slow = Completer<String?>();
    final latest = Completer<String?>();
    final updates = <bool>[];
    state.addListener(() => updates.add(state.categoryRestoring));
    prefs.failRead = false;
    prefs.pendingRead = slow;
    final first = state.retryCategory();
    expect(updates, [true]);
    expect(state.categoryError, isNull);
    prefs.pendingRead = latest;
    final second = state.retryCategory();
    latest.complete('Textbooks');
    await second;
    slow.complete('Clothing');
    await first;
    expect(state.category, 'Textbooks');
    expect(state.categoryRestoring, isFalse);
    state.dispose();
    await service.changes.close();
  });

  test('preference failures retry without blocking the listing feed', () async {
    final prefs = MemoryCategoryPreferences()..failRead = true;
    final service = StreamMarketService();
    final state = MarketState(service, testUser, categoryPreferences: prefs);
    service.changes.add([testBook()]);
    await tick();
    expect(state.categoryError, isNotNull);
    expect(state.feedReady, isTrue);
    prefs.failRead = false;
    await state.retryCategory();
    expect(state.categoryError, isNull);
    prefs.failWrite = true;
    await state.selectCategory('Textbooks');
    expect(state.categoryError, isNotNull);
    prefs.failWrite = false;
    await state.retryCategory();
    expect(state.categoryError, isNull);
    expect(prefs.values[testUser.id], 'Textbooks');
    state.dispose();
    await service.changes.close();
  });

  test(
    'category, keyword and price filters combine and exclude sold items',
    () async {
      final service = StreamMarketService();
      final state = MarketState(
        service,
        testUser,
        categoryPreferences: MemoryCategoryPreferences(),
      );
      service.changes.add([
        testBook(),
        testBook(id: 'expensive', price: 500),
        testBook(id: 'sold', sold: true),
        testBook(id: 'lamp', title: 'Desk lamp', category: 'Dorm items'),
      ]);
      await tick();
      await state.selectCategory('Textbooks');
      expect(
        state
            .search(query: ' CALCULUS ', minPrice: 50, maxPrice: 150)
            .map((item) => item.id),
        ['book'],
      );
      state.dispose();
      await service.changes.close();
    },
  );

  test('rehearsal preview never overwrites real data', () async {
    final service = StreamMarketService();
    final state = MarketState(
      service,
      testUser,
      categoryPreferences: MemoryCategoryPreferences(),
    );
    service.changes.add([testBook()]);
    await tick();
    state.previewFeed(FeedPreview.empty);
    expect(state.listings!.single.title, 'Calculus book');
    expect(state.search(), demoStatesEnabled ? isEmpty : hasLength(1));
    state.previewFeed(FeedPreview.error);
    expect(state.feedError, demoStatesEnabled);
    state.previewFeed(FeedPreview.loading);
    expect(state.feedLoading, demoStatesEnabled);
    state.previewFeed(FeedPreview.live);
    expect(state.search(), hasLength(1));
    state.dispose();
    await service.changes.close();
  });
}
