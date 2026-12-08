import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/app_state.dart';
import '../state/models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/listing_review_section.dart';
import '../widgets/ui_kit.dart';
import 'essential_booking.dart';
import 'essential_thread.dart';
import 'essentials.dart' show catColor, catColorSoft, catIcon, catLabel, mapsUriFor;

/// Full detail view for a single Essentials (local business) post. The card
/// in essentials.dart already shows the description inline, but this gives
/// the listing its own page to host reviews: clients rate the business, and
/// the business rates back whoever's messaged/booked with them.
class EssentialListingDetailScreen extends StatefulWidget {
  final EssentialListing listing;
  const EssentialListingDetailScreen({super.key, required this.listing});

  @override
  State<EssentialListingDetailScreen> createState() =>
      _EssentialListingDetailScreenState();
}

class _EssentialListingDetailScreenState
    extends State<EssentialListingDetailScreen> {
  bool _viewTracked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // HomiesScope.of() depends on an InheritedWidget, which isn't available
    // yet in initState() — didChangeDependencies() is the earliest safe spot.
    // "Views" count actual opens of the post, not cards merely scrolled past
    // in the list — recorded once per viewer, here rather than in the list.
    if (_viewTracked) return;
    _viewTracked = true;
    final listing = widget.listing;
    final state = HomiesScope.of(context);
    final uid = state.currentUser?.id;
    if (uid != null &&
        listing.postedBy != uid &&
        !listing.viewedBy.contains(uid)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        state.mutate(() => listing.viewedBy.add(uid));
      });
    }
  }

  Future<void> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri))
      await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final state = HomiesScope.of(context);
    final cu = state.currentUser!;
    final mine = listing.postedBy == cu.id;
    final business = state.findUser(listing.postedBy);
    final liked = listing.likes.contains(cu.id);

    // Distinct people who've messaged or booked with this business ("clients"),
    // most recently active first.
    final lastActivityAt = <String, String>{};
    for (final m in state.postMessages) {
      if (m.listingId != listing.id) continue;
      final otherId = m.from == listing.postedBy
          ? m.to
          : (m.to == listing.postedBy ? m.from : null);
      if (otherId == null || otherId.isEmpty) continue;
      if (!lastActivityAt.containsKey(otherId) ||
          m.at.compareTo(lastActivityAt[otherId]!) > 0) {
        lastActivityAt[otherId] = m.at;
      }
    }
    for (final b in state.essentialBookings.where(
      (b) => b.listingId == listing.id,
    )) {
      if (!lastActivityAt.containsKey(b.requestedBy) ||
          b.createdAt.compareTo(lastActivityAt[b.requestedBy]!) > 0) {
        lastActivityAt[b.requestedBy] = b.createdAt;
      }
    }
    final clientIds = lastActivityAt.keys.toList()
      ..sort((a, b) => lastActivityAt[b]!.compareTo(lastActivityAt[a]!));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          listing.businessName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: FadeSlideIn(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: catColorSoft(listing.category),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      catIcon(listing.category),
                      size: 22,
                      color: catColor(listing.category),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          listing.businessName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          catLabel(listing.category),
                          style: const TextStyle(
                            fontSize: 12,
                            color: HomiesColors.textDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => state.mutate(() {
                      if (liked) {
                        listing.likes.remove(cu.id);
                      } else {
                        listing.likes.add(cu.id);
                      }
                    }),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          liked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 20,
                          color: liked
                              ? HomiesColors.danger
                              : HomiesColors.textFaint,
                        ),
                        if (listing.likes.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text(
                            '${listing.likes.length}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: HomiesColors.textDim,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              HomiesCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Description',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      listing.description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: HomiesColors.textDim,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (listing.phone != null ||
                  listing.website != null ||
                  listing.hours != null ||
                  listing.address != null) ...[
                const SizedBox(height: 12),
                if (listing.phone != null)
                  _ContactButton(
                    icon: Icons.phone_outlined,
                    label: 'Phone',
                    value: listing.phone!,
                    color: HomiesColors.ok,
                    colorSoft: HomiesColors.okSoft,
                    colorBorder: HomiesColors.okBorder,
                    onTap: () => _launch(
                      'tel:${listing.phone!.replaceAll(RegExp(r'[^\d+]'), '')}',
                    ),
                  ),
                if (listing.website != null)
                  _ContactButton(
                    icon: Icons.language_outlined,
                    label: 'Website',
                    value: listing.website!,
                    color: HomiesColors.blue,
                    colorSoft: HomiesColors.blueSoft,
                    colorBorder: HomiesColors.blueBorder,
                    onTap: () => _launch(
                      listing.website!.startsWith('http')
                          ? listing.website!
                          : 'https://${listing.website!}',
                    ),
                  ),
                if (listing.hours != null)
                  _ContactButton(
                    icon: Icons.schedule_outlined,
                    label: 'Hours',
                    value: listing.hours!,
                    color: HomiesColors.gold,
                    colorSoft: HomiesColors.goldSoft,
                    colorBorder: HomiesColors.goldBorder,
                  ),
                if (listing.address != null)
                  _ContactButton(
                    icon: Icons.place_outlined,
                    label: 'Address',
                    value: listing.address!,
                    color: HomiesColors.pink,
                    colorSoft: HomiesColors.pinkSoft,
                    colorBorder: HomiesColors.pinkBorder,
                    onTap: () =>
                        _launch(mapsUriFor(listing.address!).toString()),
                  ),
              ],
              const SizedBox(height: 12),
              HomiesCard(
                child: Row(
                  children: [
                    Avatar(user: business),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        business?.name ?? listing.businessName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (!mine)
                      JoinedButtonBar(
                        compact: true,
                        actions: [
                          JoinedAction(
                            'Chat',
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EssentialThreadScreen(
                                  listing: listing,
                                  otherUserId: listing.postedBy,
                                ),
                              ),
                            ),
                          ),
                          JoinedAction(
                            'Book',
                            () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              builder: (_) => Padding(
                                padding: EdgeInsets.only(
                                  bottom: MediaQuery.of(
                                    context,
                                  ).viewInsets.bottom,
                                ),
                                child: EssentialBookingModal(listing: listing),
                              ),
                            ),
                            tone: ActionTone.accent,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (!mine)
                ListingReviewSection(
                  listingId: listing.id,
                  targetUserId: listing.postedBy,
                  targetUserName: business?.name ?? listing.businessName,
                  roleLabel: 'business',
                )
              else if (clientIds.isNotEmpty) ...[
                const Text(
                  'Your consumers',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Rate the people who messaged or booked with you.',
                  style: TextStyle(fontSize: 12, color: HomiesColors.textDim),
                ),
                const SizedBox(height: 12),
                for (final cId in clientIds) ...[
                  Builder(
                    builder: (_) {
                      final client = state.findUser(cId);
                      return ListingReviewSection(
                        listingId: listing.id,
                        targetUserId: cId,
                        targetUserName: client?.name ?? 'Consumer',
                        roleLabel: 'consumer',
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One contact field (phone/website/hours/address) as its own full-width
/// tappable row — a "button" per line rather than small inline text packed
/// into a shared card, so each is an unmissable, colorful tap target.
class _ContactButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color colorSoft;
  final Color colorBorder;
  final VoidCallback? onTap;
  const _ContactButton({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.colorSoft,
    required this.colorBorder,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colorSoft,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colorBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 17, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        value,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: HomiesColors.text,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right, size: 18, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
