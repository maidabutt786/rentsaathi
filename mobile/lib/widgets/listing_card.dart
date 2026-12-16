import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/listing.dart';
import 'brand.dart';

class ListingCard extends StatelessWidget {
  const ListingCard({super.key, required this.listing, this.onTap, this.trailing});

  final Listing listing;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final price = NumberFormat.currency(locale: 'en_PK', symbol: 'Rs ', decimalDigits: 0).format(listing.price);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 116,
              height: 126,
              child: listing.images.isEmpty
                  ? Container(color: const Color(0xFFF6ECE7), child: const Icon(Icons.home_work_outlined, color: brown))
                  : CachedNetworkImage(
                      imageUrl: listing.images.first,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(color: const Color(0xFFF6ECE7), child: const Icon(Icons.broken_image_outlined)),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            listing.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.25),
                          ),
                        ),
                        if (trailing != null) trailing!,
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('${listing.city} · ${listing.roomType} · ${listing.genderRule}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 12)),
                    const SizedBox(height: 6),
                    Text(price, style: const TextStyle(color: crimson, fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 13, color: muted),
                        Text(' ${listing.distanceToUniversityKm.toStringAsFixed(1)} km from campus',
                            style: const TextStyle(color: muted, fontSize: 11)),
                        const Spacer(),
                        if (listing.ai?.isDone == true)
                          StatusPill(
                            label: listing.ai!.fraudLabel == 'verified' ? 'Verified' : 'Review',
                            color: listing.ai!.fraudLabel == 'verified' ? success : warning,
                          )
                        else
                          const StatusPill(label: 'Verification pending', color: muted)
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
