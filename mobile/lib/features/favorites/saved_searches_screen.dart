import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/search_intent.dart';
import '../../core/theme.dart';
import '../../features/search/search_filters.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../widgets/states.dart';

class SavedSearchesScreen extends ConsumerWidget {
  const SavedSearchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = session.profile;
    if (profile == null) return const Center(child: CircularProgressIndicator());
    final searches = profile.savedSearches;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved searches')),
      body: searches.isEmpty
          ? const EmptyState(icon: Icons.bookmark_border, title: 'No saved searches', body: 'Run a search and tap the bookmark icon to save it here.')
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: searches.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final search = searches[index];
                final filters = SearchFilters.fromMap(search);
                final parts = [
                  if (filters.keyword.isNotEmpty) filters.keyword,
                  if (filters.roomType.isNotEmpty) roomTypes[filters.roomType] ?? filters.roomType,
                  if (filters.genderRule.isNotEmpty) genderRules[filters.genderRule] ?? filters.genderRule,
                  if (filters.universityId.isNotEmpty)
                    universities.firstWhere((uni) => uni['id'] == filters.universityId, orElse: () => {'name': 'University'})['name']!,
                  if (filters.minPrice != null || filters.maxPrice != null)
                    'Rs ${filters.minPrice?.toStringAsFixed(0) ?? '0'} – ${filters.maxPrice?.toStringAsFixed(0) ?? 'any'}',
                  if (filters.maxDistance != null) 'within ${filters.maxDistance!.toStringAsFixed(0)} km',
                ];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.search, color: crimson),
                    title: Text(parts.isEmpty ? 'All active rooms' : parts.join(' · '), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text(sortOptions[filters.sort] ?? 'Newest first', style: const TextStyle(fontSize: 11, color: muted)),
                    trailing: IconButton(
                      tooltip: 'Delete saved search',
                      onPressed: () async {
                        await ref.read(savedSearchServiceProvider).remove(profile.uid, search);
                        await session.refresh();
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                    onTap: () {
                      pendingSearch.value = filters;
                      context.go('/explore');
                    },
                  ),
                );
              },
            ),
    );
  }
}
