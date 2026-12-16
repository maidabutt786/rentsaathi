import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/listing.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/auth_service.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/states.dart';

class LandlordDashboardScreen extends ConsumerWidget {
  const LandlordDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = session.profile;
    if (profile == null) return const Center(child: CircularProgressIndicator());
    final verified = AuthService().currentUser?.emailVerified ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Landlord dashboard'),
        actions: [
          IconButton(tooltip: 'Notifications', onPressed: () => context.push('/notifications'), icon: const Icon(Icons.notifications_none)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: verified ? () => context.push('/landlord/listings/new') : null,
        backgroundColor: verified ? crimson : muted,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_home_outlined),
        label: const Text('New listing'),
      ),
      body: StreamBuilder<List<Listing>>(
        stream: ref.read(listingServiceProvider).watchOwnerListings(profile.uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) return ErrorState(message: snapshot.error.toString());
          if (!snapshot.hasData) return const LoadingList();
          final listings = snapshot.data!;
          final active = listings.where((listing) => listing.status == 'active').length;
          final views = listings.fold<int>(0, (sum, listing) => sum + listing.viewCount);
          final enquiries = listings.fold<int>(0, (sum, listing) => sum + listing.enquiryCount);
          return RefreshIndicator(
            onRefresh: () async {},
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                if (!verified) VerifyEmailBanner(onResend: () => ref.read(authServiceProvider).resendVerification()),
                if (profile.verificationStatus != 'approved')
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.verified_user_outlined, color: crimson),
                      title: const Text('Get verified'),
                      subtitle: const Text('Upload your CNIC and ownership document.'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/landlord/verification'),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _Stat(label: 'Active', value: '$active', color: success),
                    const SizedBox(width: 8),
                    _Stat(label: 'Total', value: '${listings.length}', color: brown),
                    const SizedBox(width: 8),
                    _Stat(label: 'Views', value: '$views', color: crimson),
                    const SizedBox(width: 8),
                    _Stat(label: 'Enquiries', value: '$enquiries', color: warning),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: Text('Your listings', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                    TextButton(onPressed: () => context.push('/landlord/listings/new'), child: const Text('Add')),
                  ],
                ),
                if (listings.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 20),
                    child: EmptyState(
                      icon: Icons.home_work_outlined,
                      title: 'No listings yet',
                      body: 'Publish your first room with at least 3 clear photos, rent, rules and a map pin.',
                    ),
                  )
                else
                  ...listings.map((listing) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ListingCard(
                          listing: listing,
                          onTap: () => context.push('/listings/${listing.id}'),
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Listing actions',
                            onSelected: (action) async {
                              if (action == 'edit') {
                                context.push('/landlord/listings/${listing.id}/edit');
                              } else if (action == 'toggle') {
                                await ref.read(listingServiceProvider).setStatus(listing.id, listing.isActive ? 'paused' : 'active');
                              } else if (action == 'delete') {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Delete listing?'),
                                    content: const Text('This cannot be undone.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
                                    ],
                                  ),
                                );
                                if (ok == true) await ref.read(listingServiceProvider).deleteListing(listing.id);
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(value: 'toggle', child: Text(listing.isActive ? 'Pause' : 'Activate')),
                              const PopupMenuItem(value: 'delete', child: Text('Delete')),
                            ],
                          ),
                        ),
                      )),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(color: muted, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
