import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/listing.dart';
import '../theme.dart';
import '../state/market_state.dart';
import '../widgets/data_status.dart';
import '../widgets/market_ui.dart';
import 'listing_form_screen.dart';
import 'listing_screens.dart';
import 'messages_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _listingSection = GlobalKey();
  bool _loggingOut = false;
  bool _openingConversation = false;
  String _category = 'All items';

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    try {
      await widget.onLogout();
    } catch (_) {
      if (mounted) marketFeedback(context, 'Could not log out. Try again.');
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  void _selectCategory(String value) => setState(() => _category = value);

  Future<void> _openListing(BuildContext context, Listing listing) =>
      Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ListingDetailsScreen(
            listingId: listing.id,
            onMessageSeller: _openConversation,
          ),
        ),
      );

  Future<void> _openConversation(
    BuildContext routeContext,
    Listing listing,
  ) async {
    if (_openingConversation) return;
    _openingConversation = true;
    try {
      final conversation = await routeContext
          .read<MarketState>()
          .openConversation(listing);
      if (!routeContext.mounted) return;
      await Navigator.push<void>(
        routeContext,
        MaterialPageRoute(
          builder: (_) => ConversationScreen(
            conversation: conversation,
            onOpenListing: _openListing,
          ),
        ),
      );
    } catch (_) {
      if (routeContext.mounted) {
        marketFeedback(
          routeContext,
          'Could not open the conversation. Try again.',
        );
      }
    } finally {
      _openingConversation = false;
    }
  }

  Future<bool> _createListing(BuildContext context) async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ListingFormScreen()),
    );
    if (!context.mounted || created != true) return false;
    marketFeedback(context, 'Listing published.');
    return true;
  }

  void _openMyListings() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => MyListingsScreen(
        onCreate: _createListing,
        onOpenListing: _openListing,
      ),
    ),
  );

  void _openWithListings(String title, Widget Function(List<Listing>) screen) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) {
          final market = context.watch<MarketState>();
          final listings = market.listings;
          if (market.listingError || listings == null) {
            return MarketPage(
              title: title,
              child: DataStatus(
                message: market.listingError
                    ? 'Could not load listings.'
                    : 'Loading listings',
                retry: market.listingError ? market.retryListings : null,
              ),
            );
          }
          return screen(listings);
        },
      ),
    );
  }

  void _openSearch() => _openWithListings(
    'Search',
    (items) => SearchScreen(listings: items, onOpenListing: _openListing),
  );

  void _openMessages() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => MessagesScreen(onOpenListing: _openListing),
    ),
  );

  Future<void> _sell() async {
    if (!await _createListing(context) || !mounted) return;
    _selectCategory('All items');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sectionContext = _listingSection.currentContext;
      if (mounted && sectionContext != null) {
        Scrollable.ensureVisible(sectionContext);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketState>();
    final activeListings = (market.listings ?? const <Listing>[])
        .where(
          (item) =>
              !item.isSold &&
              (_category == 'All items' || item.category == _category),
        )
        .toList();

    return MarketPage(
      title: 'CampusMarket',
      actions: [
        IconButton(
          tooltip: 'Log out',
          onPressed: _loggingOut ? null : _logout,
          icon: const Icon(Icons.logout_rounded),
        ),
        const SizedBox(width: AppSpacing.small),
      ],
      bottomNavigationBar: _MarketplaceActions(
        onMessages: _openMessages,
        onMyListings: _openMyListings,
        onSell: _sell,
      ),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _CampusIntro(),
                const SizedBox(height: AppSpacing.medium),
                OutlinedButton.icon(
                  onPressed: _openSearch,
                  style: OutlinedButton.styleFrom(
                    alignment: AlignmentDirectional.centerStart,
                    backgroundColor: AppColors.white,
                    minimumSize: const Size(0, 54),
                  ),
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Search listings & filters'),
                ),
                const SizedBox(height: AppSpacing.medium),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final category in [
                        'All items',
                        ...listingCategories,
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: AppSpacing.small,
                          ),
                          child: ChoiceChip(
                            label: Text(category),
                            selected: _category == category,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => _selectCategory(category),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                Semantics(
                  key: _listingSection,
                  header: true,
                  child: const Text('Active on campus', style: AppText.heading),
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    '${activeListings.length} ${activeListings.length == 1 ? 'listing' : 'listings'}',
                    style: AppText.note,
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
              ],
            ),
          ),
          if (market.profileError)
            SliverToBoxAdapter(
              child: DataStatus(
                message: 'Could not save your campus profile.',
                retry: market.retryProfile,
              ),
            ),
          if (market.listingError || market.listings == null)
            SliverToBoxAdapter(
              child: DataStatus(
                message: market.listingError
                    ? 'Could not load listings.'
                    : 'Loading listings',
                retry: market.listingError ? market.retryListings : null,
              ),
            )
          else if (activeListings.isEmpty)
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmptyState(
                    message: _category == 'All items'
                        ? 'No active listings yet.'
                        : 'No active listings in $_category.',
                  ),
                  if (_category != 'All items')
                    TextButton(
                      onPressed: () => _selectCategory('All items'),
                      child: const Text('Browse all items'),
                    ),
                ],
              ),
            )
          else
            SliverList.builder(
              itemCount: activeListings.length,
              itemBuilder: (context, index) {
                final listing = activeListings[index];
                return Padding(
                  key: ValueKey(listing.id),
                  padding: const EdgeInsets.only(bottom: AppSpacing.medium),
                  child: ListingCard(
                    listing: listing,
                    featured: index == 0,
                    onTap: () => _openListing(context, listing),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _MarketplaceActions extends StatelessWidget {
  const _MarketplaceActions({
    required this.onMessages,
    required this.onMyListings,
    required this.onSell,
  });

  final VoidCallback onMessages;
  final VoidCallback onMyListings;
  final VoidCallback onSell;

  @override
  Widget build(BuildContext context) {
    final shortcuts = Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: onMessages,
            style: TextButton.styleFrom(padding: const EdgeInsets.all(5)),
            child: const _ActionLabel(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Messages',
            ),
          ),
        ),
        Expanded(
          child: TextButton(
            onPressed: onMyListings,
            style: TextButton.styleFrom(padding: const EdgeInsets.all(5)),
            child: const _ActionLabel(
              icon: Icons.inventory_2_outlined,
              label: 'My listings',
            ),
          ),
        ),
      ],
    );
    final sell = ElevatedButton(
      onPressed: onSell,
      style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(5)),
      child: const _ActionLabel(icon: Icons.sell_outlined, label: '+ Sell'),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.symmetric(
          horizontal: AppSpacing.medium,
          vertical: 6,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 410 &&
                    MediaQuery.textScalerOf(context).scale(13) > 19) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [shortcuts, const SizedBox(height: 4), sell],
                  );
                }
                return Row(
                  children: [
                    Expanded(flex: 2, child: shortcuts),
                    const SizedBox(width: AppSpacing.small),
                    Expanded(child: sell),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionLabel extends StatelessWidget {
  const _ActionLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }
}

class _CampusIntro extends StatelessWidget {
  const _CampusIntro();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: AppColors.navy,
        child: Stack(
          children: [
            PositionedDirectional(
              top: -65,
              end: -76,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 220,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        for (final size in [220.0, 186.0, 152.0])
                          Container(
                            width: size,
                            height: size,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.white.withValues(alpha: .15),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.large),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SABANCI UNIVERSITY',
                    style: AppText.eyebrow.copyWith(color: AppColors.lime),
                  ),
                  const SizedBox(height: AppSpacing.small),
                  Semantics(
                    header: true,
                    child: Text(
                      'Find it on campus.',
                      style: AppText.display.copyWith(color: AppColors.white),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Buy and sell with your campus community.',
                    style: AppText.note.copyWith(color: AppColors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
