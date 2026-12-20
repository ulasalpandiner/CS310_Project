import 'package:campus_market/screens/home_screen.dart';
import 'package:campus_market/screens/search_screen.dart';
import 'package:campus_market/state/market_state.dart';
import 'package:campus_market/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/market_fakes.dart';

Future<void> mount(WidgetTester tester, MarketState state) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 1400);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        theme: campusMarketTheme(),
        home: Row(
          children: [
            Expanded(child: HomeScreen(onLogout: () async {})),
            Expanded(child: SearchScreen(onOpenListing: (_, _) async {})),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'mounted Home and Search update on create, edit, sold and delete',
    (tester) async {
      final service = StreamMarketService();
      final state = MarketState(
        service,
        testUser,
        categoryPreferences: MemoryCategoryPreferences(),
      );
      await mount(tester, state);
      service.changes.add([]);
      await tester.pumpAndSettle();
      expect(find.text('No active listings yet.'), findsNWidgets(2));

      service.changes.add([testBook()]);
      await tester.pumpAndSettle();
      expect(find.text('Calculus book'), findsNWidgets(2));
      service.changes.add([testBook(title: 'Revised calculus', price: 175)]);
      await tester.pumpAndSettle();
      expect(find.text('Calculus book'), findsNothing);
      expect(find.text('Revised calculus'), findsNWidgets(2));
      expect(find.text('TRY 175'), findsNWidgets(2));

      service.changes.add([testBook(sold: true)]);
      await tester.pumpAndSettle();
      expect(find.text('Revised calculus'), findsNothing);
      expect(find.text('No active listings yet.'), findsNWidgets(2));
      service.changes.add([testBook()]);
      await tester.pumpAndSettle();
      service.changes.add([]);
      await tester.pumpAndSettle();
      expect(find.text('Calculus book'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
      await service.changes.close();
    },
  );

  testWidgets(
    'search retains keyword and price filters across error and retry',
    (tester) async {
      final service = StreamMarketService();
      final state = MarketState(
        service,
        testUser,
        categoryPreferences: MemoryCategoryPreferences(),
      );
      await mount(tester, state);
      service.changes.add([testBook()]);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Keyword'),
        'calculus',
      );
      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Min price (TRY)'),
        '50',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Max price (TRY)'),
        '150',
      );
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(find.text('Calculus book'), findsNWidgets(2));

      service.changes.addError(StateError('Temporary outage'));
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNWidgets(2));
      expect(find.text('calculus'), findsOneWidget);
      await tester.tap(find.text('Retry').last);
      await tester.pump();
      expect(find.text('Loading listings...'), findsNWidgets(2));
      service.changes.add([testBook(price: 200)]);
      await tester.pumpAndSettle();
      expect(find.text('calculus'), findsOneWidget);
      expect(find.text('Min TRY 50'), findsOneWidget);
      expect(find.text('Max TRY 150'), findsOneWidget);
      expect(find.text('No listings match your filters.'), findsOneWidget);
      // Home has no price filter, so the edited item is still visible there.
      expect(find.text('Calculus book'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
      await service.changes.close();
    },
  );

  testWidgets('Home category and Search category remain synchronized', (
    tester,
  ) async {
    final service = StreamMarketService();
    final prefs = MemoryCategoryPreferences();
    final state = MarketState(service, testUser, categoryPreferences: prefs);
    await mount(tester, state);
    service.changes.add([
      testBook(),
      testBook(id: 'lamp', title: 'Desk lamp', category: 'Dorm items'),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Textbooks'));
    await tester.pumpAndSettle();
    expect(find.text('Calculus book'), findsNWidgets(2));
    expect(find.text('Desk lamp'), findsNothing);
    expect(find.text('Filters (1)'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(state.category, MarketState.allItems);
    expect(prefs.values[testUser.id], MarketState.allItems);
    expect(find.text('Desk lamp'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
    await service.changes.close();
  });

  testWidgets('category survives destroying and rebuilding Home', (
    tester,
  ) async {
    final prefs = MemoryCategoryPreferences();
    final service = StreamMarketService();
    var state = MarketState(service, testUser, categoryPreferences: prefs);
    await mount(tester, state);
    service.changes.add([]);
    await tester.pumpAndSettle();
    await state.selectCategory('Textbooks');
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
    state = MarketState(service, testUser, categoryPreferences: prefs);
    await mount(tester, state);
    service.changes.add([]);
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Textbooks'),
    );
    expect(chip.selected, isTrue);
    expect(find.text('Filters (1)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
    await service.changes.close();
  });
}
