import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/listing.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/states.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = session.user?.uid;
    if (uid == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      appBar: AppBar(title: const Text('Saved rooms')),
      body: StreamBuilder<Set<String>>(
        stream: ref.read(favoriteServiceProvider).watchIds(uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) return ErrorState(message: snapshot.error.toString());
          if (!snapshot.hasData) return const LoadingList();
          final ids = snapshot.data!;
          if (ids.isEmpty) {
            return EmptyState(
              icon: Icons.favorite_border,
              title: 'No saved rooms yet',
              body: 'Tap the heart on a listing to shortlist it for later.',
              action: OutlinedButton(onPressed: () => context.go('/explore'), child: const Text('Browse rooms')),
            );
          }
          return FutureBuilder<List<Listing>>(
            future: ref.read(listingServiceProvider).fetchByIds(ids.toList()),
            builder: (context, listingsSnapshot) {
              if (listingsSnapshot.hasError) return ErrorState(message: listingsSnapshot.error.toString());
              if (!listingsSnapshot.hasData) return const LoadingList();
              final listings = listingsSnapshot.data!;
              if (listings.isEmpty) return const EmptyState(icon: Icons.favorite_border, title: 'Saved rooms are gone', body: 'The landlord may have removed them.');
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: listings.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) => ListingCard(
                  listing: listings[index],
                  onTap: () => context.push('/listings/${listings[index].id}'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
