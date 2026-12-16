import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/listing.dart';
import '../../models/visit.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../widgets/ai_trust.dart';
import '../../widgets/brand.dart';
import '../../widgets/states.dart';

class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen({super.key, required this.listingId});

  final String listingId;

  @override
  ConsumerState<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  final _pageController = PageController();
  int _photo = 0;
  bool _viewed = false;
  bool _rerunning = false;
  bool _favoriteBusy = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _countView() {
    if (_viewed) return;
    _viewed = true;
    ref.read(listingServiceProvider).incrementView(widget.listingId);
  }

  Future<void> _toggleFavorite() async {
    final uid = session.user?.uid;
    if (uid == null) return;
    setState(() => _favoriteBusy = true);
    try {
      final added = await ref.read(favoriteServiceProvider).toggle(uid: uid, listingId: widget.listingId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added ? 'Saved to favorites.' : 'Removed from favorites.')));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _favoriteBusy = false);
    }
  }

  Future<void> _chat(Listing listing) async {
    final profile = session.profile;
    if (profile == null) return;
    try {
      final id = await ref.read(chatServiceProvider).ensureChat(
            studentId: profile.isLandlord ? listing.ownerId : profile.uid,
            studentName: profile.isLandlord ? listing.ownerName : profile.name,
            landlordId: profile.isLandlord ? profile.uid : listing.ownerId,
            landlordName: profile.isLandlord ? profile.name : listing.ownerName,
            listingId: listing.id,
            listingTitle: listing.title,
          );
      if (mounted) context.push('/chats/$id');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not open chat: $error')));
    }
  }

  Future<void> _call(Listing listing) async {
    if (listing.ownerPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This landlord has not shared a phone number. Use chat instead.')));
      return;
    }
    final uri = Uri.parse('tel:${listing.ownerPhone}');
    if (!await launchUrl(uri)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the phone app.')));
    }
  }

  Future<void> _share(Listing listing) async {
    final text = '${listing.title} — Rs ${listing.price.toStringAsFixed(0)}/month in ${listing.city}. Open RentSaathi to see it.';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing details copied. Paste them in any app to share.')));
  }

  Future<void> _rerun() async {
    setState(() => _rerunning = true);
    try {
      await ref.read(listingServiceProvider).rerunAnalysis(widget.listingId);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Analysis finished. The badge is updating now.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not re-run: $error')));
    } finally {
      if (mounted) setState(() => _rerunning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = session.profile;
    return StreamBuilder<Listing?>(
      stream: ref.read(listingServiceProvider).watchById(widget.listingId),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Scaffold(appBar: AppBar(), body: ErrorState(message: snapshot.error.toString()));
        if (!snapshot.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final listing = snapshot.data;
        if (listing == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Listing')),
            body: const EmptyState(icon: Icons.home_work_outlined, title: 'Listing not found', body: 'It may have been removed by the landlord or an admin.'),
          );
        }
        _countView();
        final isOwner = profile?.uid == listing.ownerId;
        final price = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs ', decimalDigits: 0).format(listing.price);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Listing'),
            actions: [
              IconButton(tooltip: 'Share', onPressed: () => _share(listing), icon: const Icon(Icons.share_outlined)),
              IconButton(
                tooltip: 'Save to favorites',
                onPressed: _favoriteBusy ? null : _toggleFavorite,
                icon: const Icon(Icons.favorite_border),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _call(listing),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('Call'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _chat(listing),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Chat'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isOwner || profile?.isLandlord == true ? null : () => context.push('/listings/${listing.id}/visit'),
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text('Visit'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: ListView(
            children: [
              SizedBox(
                height: 260,
                child: Stack(
                  children: [
                    if (listing.images.isEmpty)
                      Container(color: const Color(0xFFF6ECE7), child: const Center(child: Icon(Icons.home_work_outlined, size: 56, color: brown)))
                    else
                      PageView.builder(
                        controller: _pageController,
                        itemCount: listing.images.length,
                        onPageChanged: (index) => setState(() => _photo = index),
                        itemBuilder: (context, index) => CachedNetworkImage(
                          imageUrl: listing.images[index],
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => Container(color: const Color(0xFFF6ECE7), child: const Icon(Icons.broken_image_outlined)),
                        ),
                      ),
                    if (listing.images.length > 1)
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            listing.images.length,
                            (index) => Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: index == _photo ? Colors.white : Colors.white54,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(listing.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.2)),
                        ),
                        const SizedBox(width: 8),
                        Text(price, style: const TextStyle(color: crimson, fontWeight: FontWeight.w800, fontSize: 18)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${listing.address}, ${listing.city}',
                        style: const TextStyle(color: muted, fontSize: 12)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusPill(label: roomTypes[listing.roomType] ?? listing.roomType, color: brown),
                        StatusPill(label: genderRules[listing.genderRule] ?? listing.genderRule, color: brown),
                        StatusPill(label: '${listing.areaSqft.toStringAsFixed(0)} sqft', color: muted),
                        StatusPill(label: '${listing.distanceToUniversityKm.toStringAsFixed(1)} km', color: muted),
                        if (listing.ownerVerificationStatus == 'approved') const StatusPill(label: 'Landlord verified', color: success),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AiTrustCard(
                      ai: listing.ai,
                      images: listing.images,
                      onRerun: isOwner ? _rerun : null,
                      rerunning: _rerunning,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFFFF7E8), borderRadius: BorderRadius.circular(12)),
                      child: const Row(
                        children: [
                          Icon(Icons.sell_outlined, color: warning, size: 18),
                          SizedBox(width: 8),
                          Expanded(child: Text('Fair price: coming soon. The price-fairness model is planned for a later part.', style: TextStyle(fontSize: 12, color: ink))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text('About this room', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(listing.description, style: const TextStyle(color: muted, height: 1.5)),
                    if (listing.facilities.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text('Facilities', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: listing.facilities.map((facility) => StatusPill(label: facility, color: brown)).toList(),
                      ),
                    ],
                    const SizedBox(height: 18),
                    _LandlordCard(listing: listing, onChat: () => _chat(listing)),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(child: Text('Student reviews', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                        if (profile?.isStudent == true)
                          TextButton(onPressed: () => context.push('/listings/${listing.id}/review'), child: const Text('Write a review')),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _Reviews(listingId: listing.id, currentUserId: profile?.uid),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LandlordCard extends StatelessWidget {
  const _LandlordCard({required this.listing, required this.onChat});

  final Listing listing;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: line)),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFFFBE7EB),
            child: Text(listing.ownerName.isEmpty ? 'L' : listing.ownerName.characters.first.toUpperCase(), style: const TextStyle(color: crimson, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(listing.ownerName.isEmpty ? 'RentSaathi landlord' : listing.ownerName, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  listing.ownerVerificationStatus == 'approved' ? 'Ownership documents verified' : 'Verification pending',
                  style: TextStyle(color: listing.ownerVerificationStatus == 'approved' ? success : muted, fontSize: 11),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onChat, child: const Text('Message')),
        ],
      ),
    );
  }
}

class _Reviews extends ConsumerWidget {
  const _Reviews({required this.listingId, required this.currentUserId});

  final String listingId;
  final String? currentUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<List<Review>>(
      stream: ref.read(reviewServiceProvider).watchForListing(listingId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
        final reviews = snapshot.data!;
        if (reviews.isEmpty) return const Text('No reviews yet. Be the first student to review this room.', style: TextStyle(color: muted, fontSize: 12));
        return Column(
          children: reviews.map((review) {
            return Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(review.studentName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                      Text('${review.rating.toStringAsFixed(0)} ★', style: const TextStyle(color: warning, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(review.text, style: const TextStyle(color: muted, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Text('Authenticity check: pending (NLP module)', style: TextStyle(color: muted, fontSize: 10)),
                      const Spacer(),
                      if (currentUserId != null && review.studentId != currentUserId)
                        TextButton(
                          onPressed: () async {
                            await ref.read(reviewServiceProvider).reportReview(review.id, '');
                            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reported to the admin queue.')));
                          },
                          child: const Text('Report', style: TextStyle(fontSize: 10)),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
