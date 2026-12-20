import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/market_state.dart';
import '../theme.dart';

class ListingsState extends StatelessWidget {
  const ListingsState({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MarketState>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.large),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (provider.feedLoading) ...[
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.medium),
            const Text('Loading listings...'),
          ] else ...[
            const Icon(Icons.error_outline_rounded, color: AppColors.error),
            const SizedBox(height: AppSpacing.small),
            Semantics(
              liveRegion: true,
              child: Text('Could not load listings. Please try again.'),
            ),
            const SizedBox(height: AppSpacing.small),
            ElevatedButton.icon(
              onPressed: () => provider.refreshFeed(),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

class CategorySaveNotice extends StatelessWidget {
  const CategorySaveNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MarketState>();
    if (provider.categoryError == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(provider.categoryError!, style: AppText.note),
        ),
        TextButton(
          onPressed: () => provider.retryCategory(),
          child: const Text('Retry category preference'),
        ),
      ],
    );
  }
}

class ListingsRehearsalMenu extends StatelessWidget {
  const ListingsRehearsalMenu({super.key});

  @override
  Widget build(BuildContext context) {
    if (!demoStatesEnabled) return const SizedBox.shrink();
    final market = context.watch<MarketState>();
    return PopupMenuButton<FeedPreview>(
      tooltip: 'Rehearsal states',
      icon: const Icon(Icons.science_outlined),
      onSelected: market.previewFeed,
      itemBuilder: (_) => const [
        PopupMenuItem(value: FeedPreview.loading, child: Text('Show loading')),
        PopupMenuItem(value: FeedPreview.empty, child: Text('Show empty')),
        PopupMenuItem(
          value: FeedPreview.error,
          child: Text('Show error, then retry'),
        ),
        PopupMenuItem(
          value: FeedPreview.live,
          child: Text('Return to live data'),
        ),
      ],
    );
  }
}
