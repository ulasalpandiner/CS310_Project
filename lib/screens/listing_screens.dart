import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/listing.dart';
import '../theme.dart';
import '../state/market_state.dart';
import '../widgets/data_status.dart';
import '../widgets/market_ui.dart';
import 'listing_form_screen.dart';

class MyListingsScreen extends StatelessWidget {
  const MyListingsScreen({
    super.key,
    required this.onCreate,
    required this.onOpenListing,
  });

  final Future<bool> Function(BuildContext) onCreate;
  final Future<void> Function(BuildContext, Listing) onOpenListing;

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketState>();
    final ownListings = (market.listings ?? const <Listing>[])
        .where((item) => item.isMine)
        .toList();
    final soldCount = ownListings.where((item) => item.isSold).length;

    return MarketPage(
      title: 'My listings',
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.large),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: const Text(
                      'Your active and sold items',
                      style: AppText.heading,
                    ),
                  ),
                  if (market.listings != null && !market.listingError) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${ownListings.length - soldCount} active · $soldCount sold',
                      style: AppText.note,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.medium),
                  ElevatedButton.icon(
                    onPressed: () => onCreate(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create listing'),
                  ),
                ],
              ),
            ),
          ),
          if (market.listingError || market.listings == null)
            SliverToBoxAdapter(
              child: DataStatus(
                message: market.listingError
                    ? 'Could not load your listings.'
                    : 'Loading your listings',
                retry: market.listingError ? market.retryListings : null,
              ),
            )
          else if (ownListings.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyState(message: 'You have no listings yet.'),
            )
          else
            SliverList.builder(
              itemCount: ownListings.length,
              itemBuilder: (context, index) {
                final listing = ownListings[index];
                return Padding(
                  key: ValueKey(listing.id),
                  padding: const EdgeInsets.only(bottom: AppSpacing.extraLarge),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListingCard(
                        listing: listing,
                        onTap: () => onOpenListing(context, listing),
                      ),
                      const SizedBox(height: AppSpacing.small),
                      _ListingStatus(isSold: listing.isSold),
                      const SizedBox(height: AppSpacing.small),
                      OwnerActions(listing: listing),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class ListingDetailsScreen extends StatefulWidget {
  const ListingDetailsScreen({
    super.key,
    required this.listingId,
    required this.onMessageSeller,
  });

  final String listingId;
  final void Function(BuildContext, Listing) onMessageSeller;

  @override
  State<ListingDetailsScreen> createState() => _ListingDetailsScreenState();
}

class _ListingDetailsScreenState extends State<ListingDetailsScreen> {
  final _photoController = PageController();
  int _selectedPhoto = 0;

  @override
  void dispose() {
    _photoController.dispose();
    super.dispose();
  }

  void _selectPhoto(int index) {
    if (!_photoController.hasClients || index == _selectedPhoto) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _photoController.jumpToPage(index);
    } else {
      _photoController.animateToPage(
        index,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketState>();
    final listing = market.listing(widget.listingId);
    if (market.listingError || market.listings == null) {
      return MarketPage(
        title: 'Listing details',
        child: DataStatus(
          message: market.listingError
              ? 'Could not load the listing.'
              : 'Loading listing',
          retry: market.listingError ? market.retryListings : null,
        ),
      );
    }
    if (listing == null) {
      return const MarketPage(
        title: 'Listing details',
        child: EmptyState(message: 'This listing is no longer available.'),
      );
    }
    final photos = listing.photos;
    final selectedPhoto = photos.isEmpty
        ? 0
        : _selectedPhoto.clamp(0, photos.length - 1);
    final fallback = photos
        .where((photo) => photo.startsWith('assets/'))
        .firstOrNull;

    return MarketPage(
      title: 'Listing details',
      bottomNavigationBar: listing.isMine
          ? null
          : _ListingContactBar(
              isSold: listing.isSold,
              onMessageSeller: () => widget.onMessageSeller(context, listing),
            ),
      child: ListView(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final imageHeight = (constraints.maxWidth * .75).clamp(
                160.0,
                350.0,
              );
              return SizedBox(
                height: imageHeight,
                child: photos.length <= 1
                    ? Semantics(
                        image: true,
                        label: photos.isEmpty
                            ? 'No photo available'
                            : '${listing.title}, photo',
                        child: ListingImage(
                          source: photos.isEmpty ? '' : photos.first,
                          width: double.infinity,
                          height: imageHeight,
                          borderRadius: 20,
                          fit: BoxFit.contain,
                        ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          children: [
                            PageView.builder(
                              controller: _photoController,
                              itemCount: photos.length,
                              onPageChanged: (index) =>
                                  setState(() => _selectedPhoto = index),
                              itemBuilder: (context, index) => Semantics(
                                image: true,
                                label: '${listing.title}, photo ${index + 1}',
                                child: ListingImage(
                                  source: photos[index],
                                  fallbackSource: fallback,
                                  width: double.infinity,
                                  height: imageHeight,
                                  borderRadius: 0,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              end: AppSpacing.medium,
                              bottom: AppSpacing.medium,
                              child: IgnorePointer(
                                child: Semantics(
                                  label:
                                      'Photo ${selectedPhoto + 1} of ${photos.length}',
                                  excludeSemantics: true,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: AppColors.navy,
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      child: Text(
                                        '${selectedPhoto + 1} / ${photos.length}',
                                        style: AppText.note.copyWith(
                                          color: AppColors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              );
            },
          ),
          if (photos.length > 1) ...[
            const SizedBox(height: AppSpacing.small),
            Wrap(
              spacing: AppSpacing.small,
              runSpacing: AppSpacing.small,
              children: [
                for (var index = 0; index < photos.length; index++)
                  Semantics(
                    selected: index == selectedPhoto,
                    child: IconButton(
                      tooltip: 'View photo ${index + 1}',
                      onPressed: () => _selectPhoto(index),
                      style: IconButton.styleFrom(
                        padding: const EdgeInsets.all(2),
                        minimumSize: const Size(60, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: BorderSide(
                          color: index == selectedPhoto
                              ? AppColors.navy
                              : AppColors.control,
                          width: index == _selectedPhoto ? 2 : 1,
                        ),
                      ),
                      icon: ExcludeSemantics(
                        child: ListingImage(
                          source: photos[index],
                          fallbackSource: fallback,
                          width: 54,
                          height: 46,
                          borderRadius: 7,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.large),
          Text(listing.category, style: AppText.eyebrow),
          const SizedBox(height: 4),
          Semantics(
            header: true,
            child: Text(listing.title, style: AppText.display),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(listing.priceLabel, style: AppText.price.copyWith(fontSize: 24)),
          const SizedBox(height: AppSpacing.medium),
          Wrap(
            spacing: AppSpacing.small,
            runSpacing: AppSpacing.small,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              MarketBadge(
                label: listing.condition,
                semanticLabel: 'Condition: ${listing.condition}',
              ),
              _ListingStatus(isSold: listing.isSold),
            ],
          ),
          const SizedBox(height: AppSpacing.large),
          Semantics(
            header: true,
            child: const Text('About this item', style: AppText.heading),
          ),
          const SizedBox(height: AppSpacing.small),
          Text(listing.description),
          const SizedBox(height: AppSpacing.large),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(20),
              color: AppColors.white,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.large),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.soft,
                    foregroundColor: AppColors.navy,
                    child: Icon(Icons.person_outline_rounded),
                  ),
                  const SizedBox(width: AppSpacing.medium),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Seller: ${listing.seller}', style: AppText.price),
                        Text(
                          'Posted ${MaterialLocalizations.of(context).formatMediumDate(listing.postedAt)}',
                          style: AppText.note,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.large),
          if (listing.isMine)
            OwnerActions(listing: listing, closeOnDelete: true),
        ],
      ),
    );
  }
}

class _ListingStatus extends StatelessWidget {
  const _ListingStatus({required this.isSold});

  final bool isSold;

  @override
  Widget build(BuildContext context) {
    return MarketBadge(
      icon: isSold ? Icons.check_circle_outline_rounded : Icons.circle,
      backgroundColor: isSold ? AppColors.sand : AppColors.soft,
      label: isSold ? 'SOLD' : 'ACTIVE',
      semanticLabel: isSold ? 'Listing sold' : 'Listing active',
    );
  }
}

class _ListingContactBar extends StatelessWidget {
  const _ListingContactBar({
    required this.isSold,
    required this.onMessageSeller,
  });

  final bool isSold;
  final VoidCallback onMessageSeller;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSold ? null : onMessageSeller,
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Message seller'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OwnerActions extends StatefulWidget {
  const OwnerActions({
    super.key,
    required this.listing,
    this.closeOnDelete = false,
  });
  final Listing listing;
  final bool closeOnDelete;

  @override
  State<OwnerActions> createState() => _OwnerActionsState();
}

class _OwnerActionsState extends State<OwnerActions> {
  bool _busy = false;

  Future<void> _edit(BuildContext context) async {
    if (_busy) return;
    final listing = widget.listing;
    setState(() => _busy = true);
    try {
      final edited = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => ListingFormScreen(listing: listing)),
      );
      if (context.mounted && edited == true) {
        marketFeedback(context, 'Listing updated.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change({required bool delete}) async {
    if (_busy) return;
    final market = context.read<MarketState>();
    final id = widget.listing.id;
    final closeOnDelete = widget.closeOnDelete;
    final route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final confirmed = await confirmAction(
        context,
        title: delete ? 'Delete this listing?' : 'Mark as sold?',
        message: delete
            ? 'The listing will be removed from your items and the active feed.'
            : 'The listing will stay in My listings and leave the active feed.',
        confirmLabel: delete ? 'Delete' : 'Mark sold',
        destructive: delete,
      );
      if (!mounted || !confirmed) return;
      if (delete) {
        await market.deleteListing(id);
      } else {
        await market.markSold(id);
      }
      if (messenger.mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              delete ? 'Listing deleted.' : 'Listing marked as sold.',
            ),
          ),
        );
      }
      if (delete &&
          closeOnDelete &&
          navigator.mounted &&
          route?.isCurrent == true) {
        navigator.pop();
      }
    } catch (error) {
      if (messenger.mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              error is TimeoutException
                  ? 'Change not confirmed. Check My listings before trying again.'
                  : 'Could not change the listing. Try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.small,
      runSpacing: AppSpacing.small,
      children: [
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _edit(context),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Edit'),
        ),
        if (!widget.listing.isSold)
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _change(delete: false),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Mark as sold'),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          onPressed: _busy ? null : () => _change(delete: true),
          icon: const Icon(Icons.delete_outline_rounded, size: 18),
          label: const Text('Delete'),
        ),
      ],
    );
  }
}
