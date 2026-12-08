import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../state/models.dart';
import '../theme.dart';
import '../widgets/ui_kit.dart';
import 'essential_booking.dart';
import 'essential_detail.dart';
import 'essential_thread.dart';
import 'essentials.dart' show ListingCard;

/// The personal "starred contacts" list — every Essentials provider this
/// user has liked (the heart on an EssentialListing), surfaced as its own
/// screen instead of making them scroll back through the whole board to
/// find a business they've already vetted.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final user = state.currentUser!;
    final favorites =
        state.essentials.where((l) => l.likes.contains(user.id)).toList()
          ..sort((a, b) => b.postedAt.compareTo(a.postedAt));

    return SafeArea(
      child: FadeSlideIn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: PageHead(
                title: 'Favorite contacts',
                subtitle:
                    "Essentials providers you've starred, all in one place.",
              ),
            ),
            Expanded(
              child: favorites.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: EmptyState(
                        title: 'No favorites yet',
                        body:
                            'Tap the heart on any Essentials listing to save it here for quick access.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
                      itemCount: favorites.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: HomiesColors.border),
                      itemBuilder: (context, i) {
                        final listing = favorites[i];
                        return InkWell(
                          key: ValueKey(listing.id),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  EssentialListingDetailScreen(listing: listing),
                            ),
                          ),
                          child: ListingCard(
                            listing: listing,
                            currentUserId: user.id,
                            onLike: () => _toggleFavorite(state, listing, user.id),
                            onChat: listing.postedBy == user.id
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => EssentialThreadScreen(
                                        listing: listing,
                                        otherUserId: listing.postedBy,
                                      ),
                                    ),
                                  ),
                            onBook: listing.postedBy == user.id
                                ? null
                                : () => _showBookingSheet(context, listing),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleFavorite(HomiesState state, EssentialListing listing, String uid) {
    state.mutate(() {
      if (listing.likes.contains(uid)) {
        listing.likes.remove(uid);
      } else {
        listing.likes.add(uid);
      }
    });
  }

  void _showBookingSheet(BuildContext context, EssentialListing listing) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: EssentialBookingModal(listing: listing),
      ),
    );
  }
}
